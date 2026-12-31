import Foundation

/// Month/day range that may wrap the new year (e.g. 10/1 – 1/31).
struct MonthDayRange: Hashable {
    let startMonth: Int
    let startDay: Int
    let endMonth: Int
    let endDay: Int

    func contains(_ date: Date, calendar: Calendar = LowTidePlanner.calendar) -> Bool {
        let month = calendar.component(.month, from: date)
        let day = calendar.component(.day, from: date)
        let value = month * 100 + day
        let start = startMonth * 100 + startDay
        let end = endMonth * 100 + endDay
        return start <= end ? (value >= start && value <= end) : (value >= start || value <= end)
    }

    var label: String {
        let from = "\(startMonth)/\(startDay)", to = "\(endMonth)/\(endDay)"
        return String(localized: "\(from) ~ \(to)")
    }
}

enum ForageCategory: String, CaseIterable {
    case cephalopod = "두족류"
    case crab = "게·새우류"
    case shellfish = "패류"
    case other = "기타"

    var label: String { String(localized: String.LocalizationValue(rawValue)) }
}

struct SpeciesRule: Identifiable, Hashable {
    let name: String
    let category: ForageCategory
    /// National closed season (금어기). nil = none.
    let closedSeason: MonthDayRange?
    /// Size/condition rule (금지체장 등). nil = none.
    let sizeRule: String?
    /// Regional differences the user must check locally.
    let regionalNote: String?

    var id: String { name }

    var displayName: String { String(localized: String.LocalizationValue(name)) }
    var sizeText: String? { sizeRule.map { String(localized: String.LocalizationValue($0)) } }
    var regionalText: String? { regionalNote.map { String(localized: String.LocalizationValue($0)) } }

    func isClosed(on date: Date) -> Bool { closedSeason?.contains(date) ?? false }
}

enum RuleBook {
    /// Last time the table below was checked against the sources.
    static let verifiedOn = "2026-12-19"

    struct Source {
        let title: LocalizedStringResource
        let url: String
    }

    static let sources: [Source] = [
        Source(title: "수산자원관리법 시행령 [별표 1·2] (국가법령정보센터)", url: "https://www.law.go.kr/%EB%B2%95%EB%A0%B9/%EC%88%98%EC%82%B0%EC%9E%90%EC%9B%90%EA%B4%80%EB%A6%AC%EB%B2%95%EC%8B%9C%ED%96%89%EB%A0%B9"),
        Source(title: "인천광역시 금어기·금지체장 안내", url: "https://www.incheon.go.kr/ocean/OC020701"),
    ]

    /// Species commonly targeted while 해루질. Values follow 수산자원관리법 시행령 별표 1·2
    /// as summarised by 인천광역시. Regions can set different dates — always confirm locally.
    static let rules: [SpeciesRule] = [
        SpeciesRule(name: "낙지", category: .cephalopod,
                    closedSeason: MonthDayRange(startMonth: 6, startDay: 21, endMonth: 7, endDay: 20),
                    sizeRule: nil,
                    regionalNote: "시·도별로 금어기를 따로 고시해요. 표의 날짜는 인천 기준이에요."),
        SpeciesRule(name: "주꾸미", category: .cephalopod,
                    closedSeason: MonthDayRange(startMonth: 5, startDay: 11, endMonth: 8, endDay: 31),
                    sizeRule: nil, regionalNote: nil),
        SpeciesRule(name: "꽃게", category: .crab,
                    closedSeason: MonthDayRange(startMonth: 6, startDay: 21, endMonth: 8, endDay: 20),
                    sizeRule: "두흉갑장 6.4cm 이하 금지 · 알 붙은 암컷 금지",
                    regionalNote: "연평어장 7/1~8/31, 백령·대소청도 인근 7/16~9/15 등 해역별로 달라요."),
        SpeciesRule(name: "민꽃게(돌게)", category: .crab,
                    closedSeason: nil,
                    sizeRule: "알 붙은 암컷 금지", regionalNote: nil),
        SpeciesRule(name: "대하", category: .crab,
                    closedSeason: MonthDayRange(startMonth: 5, startDay: 1, endMonth: 6, endDay: 30),
                    sizeRule: nil, regionalNote: nil),
        SpeciesRule(name: "전복류", category: .shellfish,
                    closedSeason: MonthDayRange(startMonth: 9, startDay: 1, endMonth: 10, endDay: 31),
                    sizeRule: "각장 7cm 이하 금지 (제주 10cm)",
                    regionalNote: "제주도는 10/1~12/31이에요."),
        SpeciesRule(name: "키조개", category: .shellfish,
                    closedSeason: MonthDayRange(startMonth: 7, startDay: 1, endMonth: 8, endDay: 31),
                    sizeRule: "18cm 이하 금지 (부산·울산·강원·경북·경남)",
                    regionalNote: "체장 기준은 일부 시·도에만 적용돼요."),
        SpeciesRule(name: "해삼", category: .other,
                    closedSeason: MonthDayRange(startMonth: 7, startDay: 1, endMonth: 7, endDay: 31),
                    sizeRule: nil, regionalNote: nil),
        SpeciesRule(name: "톳", category: .other,
                    closedSeason: MonthDayRange(startMonth: 10, startDay: 1, endMonth: 1, endDay: 31),
                    sizeRule: nil,
                    regionalNote: "지역 고시를 꼭 확인하세요."),
    ]

    static func closed(on date: Date) -> [SpeciesRule] {
        rules.filter { $0.isClosed(on: date) }
    }
}
