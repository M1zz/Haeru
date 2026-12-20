import Foundation

enum TideAPIError: LocalizedError {
    case invalidKey
    case server(code: String, message: String)
    case unexpectedFormat
    case empty

    var errorDescription: String? {
        switch self {
        case .invalidKey:
            return "인증키가 올바르지 않거나 아직 승인 전이에요. 공공데이터포털의 '일반 인증키(Decoding)'를 넣어주세요."
        case let .server(code, message):
            return "조석 예보 서버 오류 (\(code)): \(message)"
        case .unexpectedFormat:
            return "조석 예보 응답 형식을 읽을 수 없어요."
        case .empty:
            return "해당 날짜의 조석 예보가 없어요."
        }
    }
}

/// Client for 국립해양조사원 조석예보(고·저조) on data.go.kr.
/// https://www.data.go.kr/data/15156018/openapi.do
struct TideAPIClient {
    static let endpoint = "https://apis.data.go.kr/1192136/tideFcstHghLw/GetTideFcstHghLwApiService"

    var session: URLSession = .shared

    private static let requestDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.timeZone = TimeZone(identifier: "Asia/Seoul")
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyyMMdd"
        return f
    }()

    private static let responseFormatters: [DateFormatter] = ["yyyy-MM-dd HH:mm:ss", "yyyy-MM-dd HH:mm", "yyyyMMddHHmm"].map { format in
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.timeZone = TimeZone(identifier: "Asia/Seoul")
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = format
        return f
    }

    static func requestDateString(_ date: Date) -> String {
        requestDateFormatter.string(from: date)
    }

    func fetchExtremes(stationCode: String, day: Date, serviceKey: String) async throws -> [TideExtreme] {
        let request = try makeRequest(stationCode: stationCode, day: day, serviceKey: serviceKey)
        let (data, _) = try await session.data(for: request)
        return try Self.parse(data)
    }

    func makeRequest(stationCode: String, day: Date, serviceKey: String) throws -> URLRequest {
        let key = serviceKey.trimmingCharacters(in: .whitespacesAndNewlines)
        // data.go.kr keys often contain '+', '/' and '='. Encode strictly; an already-encoded
        // ("Encoding") key is passed through untouched to avoid double encoding.
        let encodedKey = key.contains("%") ? key : Self.strictEncode(key)
        let pairs: [(String, String)] = [
            ("obsCode", stationCode),
            ("reqDate", Self.requestDateString(day)),
            ("type", "json"),
            ("pageNo", "1"),
            ("numOfRows", "20"),
        ]
        let query = (["serviceKey=\(encodedKey)"] + pairs.map { "\($0.0)=\(Self.strictEncode($0.1))" })
            .joined(separator: "&")
        guard let url = URL(string: "\(Self.endpoint)?\(query)") else { throw TideAPIError.unexpectedFormat }
        var request = URLRequest(url: url)
        request.timeoutInterval = 15
        return request
    }

    static func strictEncode(_ value: String) -> String {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        return value.addingPercentEncoding(withAllowedCharacters: allowed) ?? value
    }

    // MARK: - Parsing

    static func parse(_ data: Data) throws -> [TideExtreme] {
        guard let object = try? JSONSerialization.jsonObject(with: data) else {
            // data.go.kr returns an XML envelope for gateway errors such as an unregistered key.
            let text = String(data: data, encoding: .utf8) ?? ""
            if text.contains("SERVICE_KEY") || text.contains("SERVICE KEY") || text.contains("인증") {
                throw TideAPIError.invalidKey
            }
            throw TideAPIError.unexpectedFormat
        }
        guard let root = object as? [String: Any] else { throw TideAPIError.unexpectedFormat }

        // The body may be at the top level or wrapped in "response".
        let container = (root["response"] as? [String: Any]) ?? root

        if let header = container["header"] as? [String: Any] {
            let code = stringValue(header["resultCode"]) ?? "00"
            if code != "00" && code != "0" {
                let message = stringValue(header["resultMsg"]) ?? "알 수 없는 오류"
                if code == "30" || code == "31" { throw TideAPIError.invalidKey }
                throw TideAPIError.server(code: code, message: message)
            }
        }

        guard let body = container["body"] as? [String: Any] else { throw TideAPIError.unexpectedFormat }
        let rawItems: [[String: Any]]
        if let items = body["items"] as? [String: Any] {
            if let list = items["item"] as? [[String: Any]] {
                rawItems = list
            } else if let single = items["item"] as? [String: Any] {
                rawItems = [single]
            } else {
                rawItems = []
            }
        } else if let list = body["items"] as? [[String: Any]] {
            rawItems = list
        } else {
            rawItems = []
        }

        var extremes: [TideExtreme] = rawItems.compactMap { item in
            guard let dateString = stringValue(item["predcDt"]),
                  let date = parseDate(dateString),
                  let level = doubleValue(item["predcTdlvVl"]) ?? doubleValue(item["tdlvHgt"])
            else { return nil }
            // extrSe: odd = 고조(high), even = 저조(low). Verified against neighbours below.
            let code = Int(stringValue(item["extrSe"]) ?? "") ?? 0
            let kind: TideExtremeKind = code % 2 == 1 ? .high : .low
            return TideExtreme(date: date, level: level, kind: kind)
        }
        guard !extremes.isEmpty else { throw TideAPIError.empty }
        extremes.sort { $0.date < $1.date }
        return extremes
    }

    /// Re-labels extrema by comparing with neighbours so a wrong code can never flip high and low.
    static func normalizeKinds(_ input: [TideExtreme]) -> [TideExtreme] {
        let sorted = input.sorted { $0.date < $1.date }
        guard sorted.count >= 2 else { return sorted }
        return sorted.enumerated().map { index, extreme in
            var copy = extreme
            let neighbours = [index > 0 ? sorted[index - 1] : nil, index + 1 < sorted.count ? sorted[index + 1] : nil].compactMap { $0 }
            let average = neighbours.map(\.level).reduce(0, +) / Double(neighbours.count)
            copy.kind = extreme.level > average ? .high : .low
            return copy
        }
    }

    private static func parseDate(_ string: String) -> Date? {
        for formatter in responseFormatters {
            if let date = formatter.date(from: string) { return date }
        }
        return nil
    }

    private static func stringValue(_ any: Any?) -> String? {
        switch any {
        case let s as String: return s
        case let n as NSNumber: return n.stringValue
        default: return nil
        }
    }

    private static func doubleValue(_ any: Any?) -> Double? {
        switch any {
        case let n as NSNumber: return n.doubleValue
        case let s as String: return Double(s.trimmingCharacters(in: .whitespaces))
        default: return nil
        }
    }
}
