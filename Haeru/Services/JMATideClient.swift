import Foundation

enum JMATideError: LocalizedError {
    case unavailable
    case unexpectedFormat

    var errorDescription: String? {
        switch self {
        case .unavailable: return String(localized: "일본 기상청 조석표를 불러오지 못했어요. 잠시 뒤 다시 시도해주세요.")
        case .unexpectedFormat: return String(localized: "일본 기상청 조석표 형식을 읽을 수 없어요.")
        }
    }
}

/// Client for 気象庁 潮位表 (tide tables), published as one fixed-width text file per station per year.
/// https://www.data.jma.go.jp/kaiyou/db/tide/suisan/index.php — no key needed.
struct JMATideClient {
    var session: URLSession = .shared

    static func url(stationSymbol: String, year: Int) -> URL {
        URL(string: "https://www.data.jma.go.jp/kaiyou/data/db/tide/suisan/txt/\(year)/\(stationSymbol).txt")!
    }

    func fetchYear(stationSymbol: String, year: Int) async throws -> String {
        let (data, response) = try await session.data(from: Self.url(stationSymbol: stationSymbol, year: year))
        guard (response as? HTTPURLResponse)?.statusCode == 200,
              let text = String(data: data, encoding: .ascii) ?? String(data: data, encoding: .utf8)
        else { throw JMATideError.unavailable }
        return text
    }

    /// Parses a year file into extrema.
    ///
    /// Each line is one day (columns are 1-based):
    /// 1–72 hourly levels, 73–78 `YYMMDD`, 79–80 station symbol,
    /// 81–108 up to four high waters, 109–136 up to four low waters.
    /// A high/low entry is `HHMM` + a 3-character level in cm; `9999` means "none".
    /// Times are JST, which shares its offset with KST.
    static func parse(_ text: String) -> [TideExtreme] {
        var result: [TideExtreme] = []
        for rawLine in text.split(whereSeparator: \.isNewline) {
            let line = Array(rawLine.utf8)
            guard line.count >= 136 else { continue }
            func int(_ from: Int, _ length: Int) -> Int? {
                Int(String(decoding: line[from..<(from + length)], as: UTF8.self).trimmingCharacters(in: .whitespaces))
            }
            guard let yy = int(72, 2), let month = int(74, 2), let day = int(76, 2) else { continue }

            for (offset, kind) in [(80, TideExtremeKind.high), (108, .low)] {
                for slot in 0..<4 {
                    let base = offset + slot * 7
                    guard let hour = int(base, 2), let minute = int(base + 2, 2), let level = int(base + 4, 3),
                          hour < 24, minute < 60 else { continue }
                    var components = DateComponents()
                    components.year = 2000 + yy
                    components.month = month
                    components.day = day
                    components.hour = hour
                    components.minute = minute
                    guard let date = LowTidePlanner.calendar.date(from: components) else { continue }
                    result.append(TideExtreme(date: date, level: Double(level), kind: kind))
                }
            }
        }
        return result
    }
}
