import Foundation
import CoreLocation

/// A KHOA tide forecast reference station (기준항).
struct Station: Identifiable, Hashable, Codable {
    let code: String
    let name: String
    let latitude: Double
    let longitude: Double

    var id: String { code }

    var location: CLLocation { CLLocation(latitude: latitude, longitude: longitude) }
}

extension Station {
    /// Coastal KHOA tide stations useful for tidal-flat foraging.
    /// Offshore reef/beacon stations are intentionally excluded.
    static let all: [Station] = [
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

    static let defaultStation = all.first { $0.code == "DT_0001" }!

    static func nearest(to location: CLLocation) -> Station {
        all.min { $0.location.distance(from: location) < $1.location.distance(from: location) } ?? defaultStation
    }
}
