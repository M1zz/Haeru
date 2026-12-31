import Foundation

/// 국립해양조사원 고·저조 예보. 기준항마다 1년 치를 앱에 담아 두어 신호가 없는 바다에서도 보인다.
/// 파일은 `tools/fetch_tides.py` 로 만든다.
struct KoreaTideTable: Decodable {
    let first: String
    let last: String
    /// 기준항 코드 → [`first` 0시(KST)부터 지난 분, 조위 cm]
    let stations: [String: [[Int]]]

    static let bundled: KoreaTideTable? = {
        guard let url = Bundle.main.url(forResource: "korea-tides", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(KoreaTideTable.self, from: data)
    }()

    /// `start` 전날부터 `days` 일 뒤까지. 첫 밤의 앞 만조가 들어가도록 하루 앞에서 시작한다.
    func extremes(stationCode: String, start: Date, days: Int) -> [TideExtreme] {
        let calendar = LowTidePlanner.calendar
        guard let origin = Self.day(first), let rows = stations[stationCode] else { return [] }
        let from = calendar.startOfDay(for: start).addingTimeInterval(-86_400)
        let to = calendar.startOfDay(for: start).addingTimeInterval(Double(days) * 86_400)
        let all = rows.map { TideExtreme(date: origin.addingTimeInterval(Double($0[0]) * 60), level: Double($0[1]), kind: .low) }
        return TideExtreme.labelled(all).filter { $0.date >= from && $0.date < to }
    }

    private static func day(_ text: String) -> Date? {
        let parts = text.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return LowTidePlanner.calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
    }
}
