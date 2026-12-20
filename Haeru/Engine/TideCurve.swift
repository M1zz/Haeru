import Foundation

/// Continuous tide curve built from high/low extrema using cosine interpolation,
/// the standard approximation used for tide tables between turning points.
struct TideCurve {
    let extremes: [TideExtreme]

    init(extremes: [TideExtreme]) {
        self.extremes = extremes.sorted { $0.date < $1.date }
    }

    /// The pair of consecutive extrema surrounding `date`, if any.
    func segment(containing date: Date) -> (TideExtreme, TideExtreme)? {
        guard extremes.count >= 2 else { return nil }
        for index in 0..<(extremes.count - 1) {
            let a = extremes[index]
            let b = extremes[index + 1]
            if date >= a.date && date <= b.date { return (a, b) }
        }
        return nil
    }

    func level(at date: Date) -> Double? {
        guard let (a, b) = segment(containing: date) else { return nil }
        return Self.interpolate(from: a, to: b, at: date)
    }

    func phase(at date: Date) -> TidePhase? {
        guard let (a, b) = segment(containing: date) else { return nil }
        return b.level > a.level ? .flood : .ebb
    }

    func nextExtreme(after date: Date, kind: TideExtremeKind? = nil) -> TideExtreme? {
        extremes.first { $0.date > date && (kind == nil || $0.kind == kind) }
    }

    /// Samples the curve for charting.
    func samples(from start: Date, to end: Date, step: TimeInterval = 10 * 60) -> [(date: Date, level: Double)] {
        var result: [(date: Date, level: Double)] = []
        var t = start
        while t <= end {
            if let value = level(at: t) { result.append((date: t, level: value)) }
            t = t.addingTimeInterval(step)
        }
        return result
    }

    static func interpolate(from a: TideExtreme, to b: TideExtreme, at date: Date) -> Double {
        let span = b.date.timeIntervalSince(a.date)
        guard span > 0 else { return a.level }
        let x = date.timeIntervalSince(a.date) / span
        let mid = (a.level + b.level) / 2
        let amp = (a.level - b.level) / 2
        return mid + amp * cos(Double.pi * x)
    }

    /// Time on the segment a→b when the curve passes `threshold`, or nil if it never does.
    static func crossing(of threshold: Double, from a: TideExtreme, to b: TideExtreme) -> Date? {
        let mid = (a.level + b.level) / 2
        let amp = (a.level - b.level) / 2
        guard abs(amp) > 0.0001 else { return nil }
        let c = (threshold - mid) / amp
        guard c >= -1, c <= 1 else { return nil }
        let x = acos(c) / Double.pi
        return a.date.addingTimeInterval(x * b.date.timeIntervalSince(a.date))
    }
}
