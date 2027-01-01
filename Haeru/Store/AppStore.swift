import Foundation
import LeeoKit
import Observation

enum Strictness: String, CaseIterable, Identifiable, Codable {
    case conservative
    case standard

    var id: String { rawValue }

    var label: String {
        switch self {
        case .conservative: return String(localized: "보수적")
        case .standard: return String(localized: "기본")
        }
    }

    /// Fraction of the flood range above the low treated as the workable limit.
    var workableFraction: Double {
        switch self {
        case .conservative: return 0.2
        case .standard: return 0.3
        }
    }
}

@MainActor
@Observable
final class AppStore {
    // MARK: Persisted settings

    var station: Station {
        didSet {
            defaults.set(station.code, forKey: Keys.station)
            if oldValue != station {
                // Never show one station's tides under another station's name.
                extremes = []
                Task { await refresh() }
            }
        }
    }

    var safetyMarginMinutes: Int {
        didSet { defaults.set(safetyMarginMinutes, forKey: Keys.margin) }
    }

    var strictness: Strictness {
        didSet { defaults.set(strictness.rawValue, forKey: Keys.strictness) }
    }

    var includeDaytime: Bool {
        didSet { defaults.set(includeDaytime, forKey: Keys.daytime) }
    }

    var hasAcceptedNotice: Bool {
        didSet { defaults.set(hasAcceptedNotice, forKey: Keys.notice) }
    }

    var activeSession: ActiveSession? {
        didSet {
            if let activeSession, let data = try? JSONEncoder().encode(activeSession) {
                defaults.set(data, forKey: Keys.session)
            } else {
                defaults.removeObject(forKey: Keys.session)
            }
        }
    }

    // MARK: Data

    private(set) var extremes: [TideExtreme] = []
    private(set) var isLoading = false
    private(set) var errorMessage: String?
    private(set) var lastUpdated: Date?

    static let daysToLoad = 15

    @ObservationIgnored private let defaults = UserDefaults.standard
    @ObservationIgnored private let repository = TideRepository()
    @ObservationIgnored private let locationProvider = LocationProvider()

    private enum Keys {
        static let station = "station"
        static let margin = "safetyMargin"
        static let strictness = "strictness"
        static let daytime = "includeDaytime"
        static let notice = "acceptedNotice"
        static let session = "activeSession"
    }

    init() {
        let defaults = UserDefaults.standard
        let code = defaults.string(forKey: Keys.station)
        station = Station.all.first { $0.code == code } ?? Station.defaultStation
        let margin = defaults.integer(forKey: Keys.margin)
        safetyMarginMinutes = margin == 0 ? 30 : margin
        strictness = Strictness(rawValue: defaults.string(forKey: Keys.strictness) ?? "") ?? .standard
        includeDaytime = defaults.bool(forKey: Keys.daytime)
        hasAcceptedNotice = defaults.bool(forKey: Keys.notice)
        if let data = defaults.data(forKey: Keys.session),
           let session = try? JSONDecoder().decode(ActiveSession.self, from: data),
           session.exitDeadline.addingTimeInterval(3 * 3600) > .now {
            activeSession = session
        } else {
            activeSession = nil
        }
    }

    // MARK: Derived

    var curve: TideCurve { TideCurve(extremes: extremes) }

    var plannerOptions: LowTidePlanner.Options {
        var options = LowTidePlanner.Options()
        options.workableFraction = strictness.workableFraction
        options.safetyMarginMinutes = safetyMarginMinutes
        options.includeDaytime = includeDaytime
        return options
    }

    var planner: LowTidePlanner { LowTidePlanner(curve: curve, options: plannerOptions) }

    func upcomingWindows(now: Date = .now) -> [LowTideWindow] {
        planner.upcomingWindows(from: now)
    }

    /// Every low-tide window in the loaded period, day or night. Used to draw the tide picture.
    var allWindows: [LowTideWindow] {
        var options = plannerOptions
        options.includeDaytime = true
        return LowTidePlanner(curve: curve, options: options).windows()
    }

    /// The window the user is in right now or will be in next, regardless of night filter.
    func currentOrNextWindow(now: Date = .now) -> LowTideWindow? {
        var options = plannerOptions
        options.includeDaytime = true
        return LowTidePlanner(curve: curve, options: options)
            .windows()
            .first { $0.exitDeadline > now }
    }

    // MARK: Actions

    func refresh() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        let now = Date.now
        let asked = station
        if let symbol = asked.jmaSymbol {
            // Japan needs no key: JMA publishes its tide tables openly.
            do {
                let result = try await repository.japanExtremes(stationSymbol: symbol, start: now, days: Self.daysToLoad)
                // The user may have picked another station while this one was loading.
                guard asked == station else { return }
                extremes = result
                lastUpdated = now
                await repository.pruneOld(before: now)
            } catch {
                guard asked == station else { return }
                errorMessage = error.localizedDescription
            }
            return
        }
        // Korea: a year of predictions ships inside the app.
        extremes = KoreaTideTable.bundled?.extremes(stationCode: station.code, start: now, days: Self.daysToLoad) ?? []
        lastUpdated = now
        if curve.nextExtreme(after: now) == nil {
            errorMessage = String(localized: "담아 둔 물때가 끝났어요. 앱을 업데이트하면 새 물때를 볼 수 있어요.")
        }
    }

    func useNearestStation() async {
        guard let location = await locationProvider.currentLocation() else {
            errorMessage = String(localized: "위치를 가져오지 못했어요. 설정에서 위치 권한을 확인하거나 기준항을 직접 골라주세요.")
            return
        }
        station = Station.nearest(to: location)
    }

    func startSession(for window: LowTideWindow) async -> Bool {
        let granted = await SessionNotifier.requestAuthorization()
        await SessionNotifier.schedule(for: window, station: station)
        activeSession = ActiveSession(
            stationCode: station.code,
            stationName: station.displayName,
            lowTime: window.low.date,
            exitDeadline: window.exitDeadline,
            startedAt: .now
        )
        LeeoAnalyticsCenter.track(.coreAction("session"))
        return granted
    }

    func endSession() {
        SessionNotifier.cancelAll()
        activeSession = nil
        LeeoEngagement.shared.registerSignificantEvent()
    }
}
