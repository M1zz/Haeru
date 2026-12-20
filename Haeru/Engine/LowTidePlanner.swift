import Foundation

/// Turns raw extrema into decisions: which nights are good, when to go in, when to get out.
struct LowTidePlanner {
    struct Options {
        /// Fraction of the following flood range above the low at which the flat is
        /// considered no longer workable. Lower = more conservative.
        var workableFraction: Double = 0.3
        /// Minutes subtracted from the flood threshold time to give walking time back to shore.
        var safetyMarginMinutes: Int = 30
        /// Local hours that count as "night" for 해루질 (start inclusive, end exclusive, wraps midnight).
        var nightStartHour: Int = 18
        var nightEndHour: Int = 5
        var includeDaytime: Bool = false
    }

    static let calendar: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Seoul")!
        cal.locale = Locale(identifier: "ko_KR")
        return cal
    }()

    let curve: TideCurve
    let options: Options

    func windows() -> [LowTideWindow] {
        let ex = curve.extremes
        guard ex.count >= 3 else { return [] }

        let lows = ex.filter { $0.kind == .low }.map(\.level)
        let highs = ex.filter { $0.kind == .high }.map(\.level)
        guard let minLow = lows.min(), let maxHigh = highs.max(), maxHigh > minLow else { return [] }
        let fullRange = maxHigh - minLow

        var result: [LowTideWindow] = []
        for index in ex.indices where ex[index].kind == .low {
            guard index + 1 < ex.count, ex[index + 1].kind == .high else { continue }
            let low = ex[index]
            let nextHigh = ex[index + 1]
            let previousHigh: TideExtreme? = (index > 0 && ex[index - 1].kind == .high) ? ex[index - 1] : nil

            let floodRange = nextHigh.level - low.level
            guard floodRange > 0 else { continue }
            let threshold = low.level + options.workableFraction * floodRange

            guard let floodTime = TideCurve.crossing(of: threshold, from: low, to: nextHigh) else { continue }

            let start: Date
            if let previousHigh, let ebbTime = TideCurve.crossing(of: threshold, from: previousHigh, to: low) {
                start = ebbTime
            } else {
                // Without the previous high, mirror the flood side around the low.
                start = low.date.addingTimeInterval(-floodTime.timeIntervalSince(low.date))
            }

            let deadline = floodTime.addingTimeInterval(-Double(options.safetyMarginMinutes) * 60)
            let ratio = (low.level - minLow) / fullRange
            let grade: ExposureGrade = ratio < 0.10 ? .deep : (ratio < 0.22 ? .normal : .shallow)

            let window = LowTideWindow(
                low: low,
                previousHigh: previousHigh,
                nextHigh: nextHigh,
                workableStart: start,
                floodThresholdTime: floodTime,
                exitDeadline: max(deadline, start),
                thresholdLevel: threshold,
                exposure: grade,
                exposureRatio: ratio,
                isNight: isNight(low.date)
            )
            result.append(window)
        }
        return result
    }

    /// Upcoming windows worth going out for, soonest first.
    func upcomingWindows(from now: Date, days: Int = 7) -> [LowTideWindow] {
        let limit = now.addingTimeInterval(Double(days) * 86_400)
        return windows().filter { window in
            window.exitDeadline > now
                && window.low.date < limit
                && (options.includeDaytime || window.isNight)
        }
    }

    func isNight(_ date: Date) -> Bool {
        let hour = Self.calendar.component(.hour, from: date)
        if options.nightStartHour > options.nightEndHour {
            return hour >= options.nightStartHour || hour < options.nightEndHour
        }
        return hour >= options.nightStartHour && hour < options.nightEndHour
    }

    /// "목요일 밤" style label. Early-morning lows belong to the previous evening.
    static func nightLabel(for date: Date) -> String {
        let hour = calendar.component(.hour, from: date)
        let base = hour < 5 ? calendar.date(byAdding: .day, value: -1, to: date)! : date
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = calendar.locale
        formatter.dateFormat = "M/d EEEE"
        let dayPart: String
        switch hour {
        case 0..<5, 18..<24: dayPart = "밤"
        case 5..<12: dayPart = "오전"
        default: dayPart = "오후"
        }
        return "\(formatter.string(from: base)) \(dayPart)"
    }
}
