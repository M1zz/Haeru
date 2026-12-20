import Foundation

/// Synthetic tide data so the UI can be explored before an API key is entered.
/// NOT real predictions. The app labels demo mode everywhere and disables alerts in it.
enum DemoTideGenerator {
    static func extremes(start: Date, days: Int) -> [TideExtreme] {
        let calendar = LowTidePlanner.calendar
        let origin = calendar.date(byAdding: .day, value: -1, to: calendar.startOfDay(for: start))!
        let end = origin.addingTimeInterval(Double(days + 1) * 86_400)
        let semidiurnal = 12.42 * 3600.0
        let springNeap = 14.77 * 86_400.0

        func level(_ t: Date) -> Double {
            let s = t.timeIntervalSince(origin)
            let amplitude = 260 + 110 * cos(2 * .pi * s / springNeap)
            return 360 + amplitude * cos(2 * .pi * (s - 4 * 3600) / semidiurnal)
        }

        var result: [TideExtreme] = []
        let step: TimeInterval = 5 * 60
        var t = origin.addingTimeInterval(step)
        while t < end {
            let previous = level(t.addingTimeInterval(-step))
            let current = level(t)
            let next = level(t.addingTimeInterval(step))
            if current > previous && current >= next {
                result.append(TideExtreme(date: t, level: current.rounded(), kind: .high))
            } else if current < previous && current <= next {
                result.append(TideExtreme(date: t, level: current.rounded(), kind: .low))
            }
            t = t.addingTimeInterval(step)
        }
        return result
    }
}
