import Foundation

enum Formatters {
    static let time: DateFormatter = make(ko: "HH:mm", en: "HH:mm")
    static let dayTime: DateFormatter = make(ko: "M/d (E) HH:mm", en: "E, MMM d, HH:mm")
    static let day: DateFormatter = make(ko: "M/d", en: "MMM d")
    static let weekday: DateFormatter = make(ko: "EEEE", en: "EEEE")

    /// Tide times are always shown on the coast's clock (KST and JST share one), in the app's language.
    private static func make(ko: String, en: String) -> DateFormatter {
        let korean = Bundle.main.preferredLocalizations.first == "ko"
        let f = DateFormatter()
        f.calendar = LowTidePlanner.calendar
        f.timeZone = LowTidePlanner.calendar.timeZone
        f.locale = Locale(identifier: korean ? "ko_KR" : "en_US_POSIX")
        f.dateFormat = korean ? ko : en
        return f
    }

    static func duration(_ interval: TimeInterval) -> String {
        let minutes = max(0, Int(interval / 60))
        let h = minutes / 60
        let m = minutes % 60
        if h == 0 { return String(localized: "\(m)분") }
        return m == 0 ? String(localized: "\(h)시간") : String(localized: "\(h)시간 \(m)분")
    }

    static func level(_ cm: Double) -> String {
        "\(Int(cm.rounded()))cm"
    }
}
