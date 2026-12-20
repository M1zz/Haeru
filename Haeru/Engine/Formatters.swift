import Foundation

enum Formatters {
    static let time: DateFormatter = make("HH:mm")
    static let dayTime: DateFormatter = make("M/d (E) HH:mm")

    private static func make(_ format: String) -> DateFormatter {
        let f = DateFormatter()
        f.calendar = LowTidePlanner.calendar
        f.timeZone = TimeZone(identifier: "Asia/Seoul")
        f.locale = Locale(identifier: "ko_KR")
        f.dateFormat = format
        return f
    }

    static func duration(_ interval: TimeInterval) -> String {
        let minutes = max(0, Int(interval / 60))
        let h = minutes / 60
        let m = minutes % 60
        if h == 0 { return "\(m)분" }
        return m == 0 ? "\(h)시간" : "\(h)시간 \(m)분"
    }

    static func level(_ cm: Double) -> String {
        "\(Int(cm.rounded()))cm"
    }
}
