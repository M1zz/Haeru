import Foundation
import CoreLocation

enum Country: String, CaseIterable, Identifiable {
    case korea
    case japan

    var id: String { rawValue }

    var label: String {
        switch self {
        case .korea: return String(localized: "한국")
        case .japan: return String(localized: "일본")
        }
    }

    /// Who publishes the tide predictions we show for this country.
    var sourceName: String {
        switch self {
        case .korea: return String(localized: "국립해양조사원 조석예보(고·저조)")
        case .japan: return String(localized: "일본 기상청 조석표")
        }
    }

    /// Who to call when the tide cuts you off: 119 in Korea (122 was merged into it in 2016), the coast guard's 118 in Japan.
    var emergencyNumber: String {
        switch self {
        case .korea: return "119"
        case .japan: return "118"
        }
    }
}

/// A tide prediction reference station (기준항): KHOA in Korea, JMA in Japan.
struct Station: Identifiable, Hashable, Codable {
    let code: String
    let name: String
    let latitude: Double
    let longitude: Double

    var id: String { code }

    var displayName: String { String(localized: String.LocalizationValue(name)) }

    var location: CLLocation { CLLocation(latitude: latitude, longitude: longitude) }

    /// Japanese stations are stored as `JP_` + the JMA station symbol.
    var country: Country { code.hasPrefix("JP_") ? .japan : .korea }

    var jmaSymbol: String? { country == .japan ? String(code.dropFirst(3)) : nil }
}

extension Station {
    /// Coastal KHOA tide stations useful for tidal-flat foraging.
    /// Offshore reef/beacon stations are intentionally excluded.
    static let korea: [Station] = [
        Station(code: "DT_0032", name: "강화대교", latitude: 37.73194, longitude: 126.52222),
        Station(code: "DT_0044", name: "영종대교", latitude: 37.54555, longitude: 126.58444),
        Station(code: "DT_0001", name: "인천", latitude: 37.45194, longitude: 126.59222),
        Station(code: "DT_0043", name: "영흥도", latitude: 37.23861, longitude: 126.42861),
        Station(code: "DT_0008", name: "안산", latitude: 37.19222, longitude: 126.64722),
        Station(code: "DT_0002", name: "평택", latitude: 36.96694, longitude: 126.82277),
        Station(code: "DT_0017", name: "대산", latitude: 37.0075, longitude: 126.35277),
        Station(code: "DT_0050", name: "태안", latitude: 36.91305, longitude: 126.23888),
        Station(code: "DT_0025", name: "보령", latitude: 36.40638, longitude: 126.48611),
        Station(code: "DT_0024", name: "장항", latitude: 36.00694, longitude: 126.6875),
        Station(code: "DT_0018", name: "군산", latitude: 35.97555, longitude: 126.56305),
        Station(code: "DT_0003", name: "영광", latitude: 35.42611, longitude: 126.42055),
        Station(code: "DT_0007", name: "목포", latitude: 34.77972, longitude: 126.37555),
        Station(code: "DT_0028", name: "진도", latitude: 34.37777, longitude: 126.30861),
        Station(code: "DT_0027", name: "완도", latitude: 34.31555, longitude: 126.75972),
        Station(code: "DT_0026", name: "고흥발포", latitude: 34.48111, longitude: 127.34277),
        Station(code: "DT_0016", name: "여수", latitude: 34.74722, longitude: 127.76555),
        Station(code: "DT_0049", name: "광양", latitude: 34.90367, longitude: 127.75483),
        Station(code: "DT_0014", name: "통영", latitude: 34.82777, longitude: 128.43472),
        Station(code: "DT_0029", name: "거제도", latitude: 34.80138, longitude: 128.69916),
        Station(code: "DT_0005", name: "부산", latitude: 35.09638, longitude: 129.03527),
        Station(code: "DT_0020", name: "울산", latitude: 35.50194, longitude: 129.38722),
        Station(code: "DT_0011", name: "후포", latitude: 36.6775, longitude: 129.45305),
        Station(code: "DT_0006", name: "묵호", latitude: 37.55027, longitude: 129.11638),
        Station(code: "DT_0012", name: "속초", latitude: 38.20722, longitude: 128.59416),
        Station(code: "DT_0004", name: "제주", latitude: 33.5275, longitude: 126.54305),
        Station(code: "DT_0022", name: "성산포", latitude: 33.47472, longitude: 126.92777),
        Station(code: "DT_0010", name: "서귀포", latitude: 33.24, longitude: 126.56166),
        Station(code: "DT_0023", name: "모슬포", latitude: 33.21444, longitude: 126.25111),
    ]

    /// JMA tide stations near well-known tidal flats and 潮干狩り coasts, west to east.
    static let japan: [Station] = [
        Station(code: "JP_QE", name: "쓰시마 이즈하라", latitude: 34.2, longitude: 129.3),
        Station(code: "JP_QF", name: "하카타 (후쿠오카)", latitude: 33.6167, longitude: 130.4),
        Station(code: "JP_KA", name: "가라쓰", latitude: 33.4667, longitude: 129.9667),
        Station(code: "JP_QD", name: "사세보", latitude: 33.15, longitude: 129.7167),
        Station(code: "JP_NS", name: "나가사키", latitude: 32.7333, longitude: 129.8667),
        Station(code: "JP_OU", name: "오우라 (아리아케해)", latitude: 32.9833, longitude: 130.2167),
        Station(code: "JP_O6", name: "오무타 (아리아케해)", latitude: 33.0167, longitude: 130.4167),
        Station(code: "JP_KU", name: "구마모토", latitude: 32.75, longitude: 130.5667),
        Station(code: "JP_O5", name: "야쓰시로", latitude: 32.5167, longitude: 130.5667),
        Station(code: "JP_KG", name: "가고시마", latitude: 31.6, longitude: 130.5667),
        Station(code: "JP_QC", name: "오이타", latitude: 33.2667, longitude: 131.6833),
        Station(code: "JP_MO", name: "모지 (기타큐슈)", latitude: 33.95, longitude: 130.95),
        Station(code: "JP_WH", name: "우베", latitude: 33.9333, longitude: 131.25),
        Station(code: "JP_Q8", name: "히로시마", latitude: 34.35, longitude: 132.4667),
        Station(code: "JP_MT", name: "마쓰야마", latitude: 33.8667, longitude: 132.7167),
        Station(code: "JP_UN", name: "우노 (오카야마)", latitude: 34.4833, longitude: 133.95),
        Station(code: "JP_TA", name: "다카마쓰", latitude: 34.35, longitude: 134.05),
        Station(code: "JP_KB", name: "고베", latitude: 34.6833, longitude: 135.1833),
        Station(code: "JP_OS", name: "오사카", latitude: 34.65, longitude: 135.4333),
        Station(code: "JP_WY", name: "와카야마", latitude: 34.2167, longitude: 135.15),
        Station(code: "JP_TB", name: "도바", latitude: 34.4833, longitude: 136.8167),
        Station(code: "JP_G3", name: "욧카이치", latitude: 34.9667, longitude: 136.6333),
        Station(code: "JP_NG", name: "나고야", latitude: 35.0833, longitude: 136.8833),
        Station(code: "JP_SM", name: "시미즈 (시즈오카)", latitude: 35.0167, longitude: 138.5167),
        Station(code: "JP_QS", name: "요코하마", latitude: 35.45, longitude: 139.65),
        Station(code: "JP_TK", name: "도쿄", latitude: 35.65, longitude: 139.7667),
        Station(code: "JP_KZ", name: "기사라즈", latitude: 35.3667, longitude: 139.9167),
        Station(code: "JP_CB", name: "지바", latitude: 35.6, longitude: 140.1),
        Station(code: "JP_NH", name: "나하 (오키나와)", latitude: 26.2167, longitude: 127.6667),
        Station(code: "JP_IS", name: "이시가키", latitude: 24.3333, longitude: 124.1667),
    ]

    static let all: [Station] = korea + japan

    static func stations(in country: Country) -> [Station] {
        country == .japan ? japan : korea
    }

    static let defaultStation = all.first { $0.code == "DT_0001" }!

    static func nearest(to location: CLLocation) -> Station {
        all.min { $0.location.distance(from: location) < $1.location.distance(from: location) } ?? defaultStation
    }
}
