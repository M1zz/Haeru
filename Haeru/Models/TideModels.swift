import Foundation

enum TideExtremeKind: String, Codable {
    case high
    case low
}

/// One high or low water prediction (고조/저조).
struct TideExtreme: Codable, Hashable, Identifiable {
    let date: Date
    /// Predicted level in centimetres above the station datum.
    let level: Double
    var kind: TideExtremeKind

    var id: Date { date }

    /// Labels each extremum by comparing it with its neighbours, so a wrong code in the source can never flip high and low.
    static func labelled(_ input: [TideExtreme]) -> [TideExtreme] {
        let sorted = input.sorted { $0.date < $1.date }
        guard sorted.count >= 2 else { return sorted }
        return sorted.enumerated().map { index, extreme in
            var copy = extreme
            let neighbours = [index > 0 ? sorted[index - 1] : nil, index + 1 < sorted.count ? sorted[index + 1] : nil].compactMap { $0 }
            copy.kind = extreme.level > neighbours.map(\.level).reduce(0, +) / Double(neighbours.count) ? .high : .low
            return copy
        }
    }
}

enum TidePhase {
    case ebb    // 날물 (water going out)
    case flood  // 들물 (water coming in)

    var label: String {
        switch self {
        case .ebb: return String(localized: "날물 · 물 빠지는 중")
        case .flood: return String(localized: "들물 · 물 들어오는 중")
        }
    }
}

/// How far the water drops at a given low tide, relative to the loaded period.
enum ExposureGrade: Int, Comparable {
    case deep = 0     // 물 많이 빠짐
    case normal = 1   // 보통
    case shallow = 2  // 적게 빠짐

    static func < (lhs: ExposureGrade, rhs: ExposureGrade) -> Bool { lhs.rawValue < rhs.rawValue }

    var label: String {
        switch self {
        case .deep: return String(localized: "물 많이 빠짐")
        case .normal: return String(localized: "보통")
        case .shallow: return String(localized: "적게 빠짐")
        }
    }

    var symbol: String {
        switch self {
        case .deep: return "water.waves.and.arrow.down"
        case .normal: return "water.waves"
        case .shallow: return "water.waves.and.arrow.up"
        }
    }
}

/// A workable low-tide window, translated into decisions.
struct LowTideWindow: Identifiable, Hashable {
    let low: TideExtreme
    let previousHigh: TideExtreme?
    let nextHigh: TideExtreme
    /// When the water drops below the workable threshold.
    let workableStart: Date
    /// When the rising water passes the workable threshold (before safety margin).
    let floodThresholdTime: Date
    /// floodThresholdTime minus the user's safety margin. This is the 철수 마감.
    let exitDeadline: Date
    let thresholdLevel: Double
    let exposure: ExposureGrade
    /// 0 = lowest low in the loaded period, 1 = highest high.
    let exposureRatio: Double
    let isNight: Bool

    var id: Date { low.date }
}

struct ActiveSession: Codable, Equatable {
    let stationCode: String
    let stationName: String
    let lowTime: Date
    let exitDeadline: Date
    let startedAt: Date

    var country: Country { stationCode.hasPrefix("JP_") ? .japan : .korea }
}

extension LowTideWindow {
    /// What someone waiting at home needs: when to expect a call, and whom to call if none comes.
    func plan(near station: Station) -> String {
        [
            String(localized: "해루질 다녀올게요."),
            String(localized: "물때 기준: \(station.displayName)"),
            String(localized: "들어가기: \(Formatters.dayTime.string(from: workableStart))"),
            String(localized: "나오기: \(Formatters.dayTime.string(from: exitDeadline))"),
            String(localized: "나올 시각이 지나도 연락이 안 되면 \(station.country.emergencyNumber)에 신고해 주세요."),
        ].joined(separator: "\n")
    }
}
