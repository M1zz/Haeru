import XCTest
@testable import Haeru

private func kst(_ y: Int, _ mo: Int, _ d: Int, _ h: Int = 0, _ mi: Int = 0) -> Date {
    LowTidePlanner.calendar.date(from: DateComponents(year: y, month: mo, day: d, hour: h, minute: mi))!
}

/// 물때: 앱에 담긴 1년 치가 모든 기준항에 빈 날 없이 있고, 국립해양조사원 값과 같다.
final class BundledTideTests: XCTestCase {
    private let table = KoreaTideTable.bundled

    func testEveryKoreanStationHasEveryDay() throws {
        let table = try XCTUnwrap(table)
        for station in Station.korea {
            let rows = try XCTUnwrap(table.stations[station.code], "\(station.name) 물때가 없다")
            // 하루에 고조 · 저조가 하나도 없는 날이 있으면 화면에 엉뚱한 곡선이 그려진다.
            let longest = zip(rows, rows.dropFirst()).map { $1[0] - $0[0] }.max() ?? .max
            XCTAssertLessThan(longest, 26 * 60, "\(station.name) 에 빈 날이 있다")
            XCTAssertGreaterThan(rows.last?[0] ?? 0, 366 * 24 * 60, "\(station.name) 이 2027년 끝까지 없다")
        }
    }

    func testKnownValuesAtIncheon() throws {
        let day = try XCTUnwrap(table).extremes(stationCode: "DT_0001", start: kst(2027, 6, 30, 12), days: 1)
            .filter { $0.date >= kst(2027, 6, 30) }
        XCTAssertEqual(day.first, TideExtreme(date: kst(2027, 6, 30, 0, 35), level: 710, kind: .high))
        XCTAssertEqual(day.dropFirst().first, TideExtreme(date: kst(2027, 6, 30, 6, 52), level: 318, kind: .low))
    }

    func testHighAndLowTakeTurns() throws {
        let list = try XCTUnwrap(table).extremes(stationCode: "DT_0001", start: kst(2027, 3, 1), days: 15)
        XCTAssertGreaterThan(list.count, 50)
        for (a, b) in zip(list, list.dropFirst()) { XCTAssertNotEqual(a.kind, b.kind) }
    }

    func testJapaneseTableIsRead() {
        let none = "9999999"
        let line = String(repeating: "  0", count: 24) + "27 1 1TK"
            + " 430190" + none + none + none   // 만조: 04:30, 190cm
            + "1130 20" + none + none + none   // 간조: 11:30, 20cm
        let list = JMATideClient.parse(line)
        XCTAssertTrue(list.contains(TideExtreme(date: kst(2027, 1, 1, 4, 30), level: 190, kind: .high)))
        XCTAssertTrue(list.contains(TideExtreme(date: kst(2027, 1, 1, 11, 30), level: 20, kind: .low)))
    }
}

/// 철수 마감: 물이 기준을 넘기 전에, 정한 여유만큼 일찍 나오라고 한다.
final class ExitDeadlineTests: XCTestCase {
    private let curve = TideCurve(extremes: [
        TideExtreme(date: kst(2027, 1, 1, 15), level: 800, kind: .high),
        TideExtreme(date: kst(2027, 1, 1, 21), level: 100, kind: .low),
        TideExtreme(date: kst(2027, 1, 2, 3), level: 800, kind: .high),
    ])

    private func window(_ change: (inout LowTidePlanner.Options) -> Void = { _ in }) throws -> LowTideWindow {
        var options = LowTidePlanner.Options()
        change(&options)
        return try XCTUnwrap(LowTidePlanner(curve: curve, options: options).windows().first)
    }

    func testDeadlineIsBeforeTheWaterReachesTheLimit() throws {
        let w = try window()
        XCTAssertEqual(w.floodThresholdTime.timeIntervalSince(w.exitDeadline), 30 * 60, accuracy: 1)
        XCTAssertEqual(try XCTUnwrap(curve.level(at: w.floodThresholdTime)), 310, accuracy: 1)
        XCTAssertLessThan(try XCTUnwrap(curve.level(at: w.exitDeadline)), 310)
        XCTAssertLessThan(w.workableStart, w.low.date)
    }

    func testPlanTellsWhenToComeOutAndWhomToCall() throws {
        let w = try window()
        let station = try XCTUnwrap(Station.korea.first)
        let plan = w.plan(near: station)
        XCTAssertTrue(plan.contains(Formatters.dayTime.string(from: w.exitDeadline)), plan)
        XCTAssertTrue(plan.contains("119"), plan)
        XCTAssertFalse(plan.contains("%"), plan)
    }

    func testLongerMarginAndCautiousMeanLeavingEarlier() throws {
        let normal = try window()
        XCTAssertEqual(normal.exitDeadline.timeIntervalSince(try window { $0.safetyMarginMinutes = 60 }.exitDeadline), 30 * 60, accuracy: 1)
        XCTAssertLessThan(try window { $0.workableFraction = Strictness.conservative.workableFraction }.exitDeadline, normal.exitDeadline)
    }

    func testOnlyNightLowsUnlessAsked() throws {
        let day = TideCurve(extremes: curve.extremes.map { TideExtreme(date: $0.date.addingTimeInterval(-9 * 3600), level: $0.level, kind: $0.kind) })
        XCTAssertTrue(LowTidePlanner(curve: day, options: .init()).upcomingWindows(from: kst(2027, 1, 1)).isEmpty)
        var all = LowTidePlanner.Options()
        all.includeDaytime = true
        XCTAssertEqual(LowTidePlanner(curve: day, options: all).upcomingWindows(from: kst(2027, 1, 1)).count, 1)
    }
}

/// 철수 알림: 간조 · 30분 전 · 15분 전 · 마감에 울리고, 그 나라의 신고 번호를 말한다.
final class ExitAlertTests: XCTestCase {
    private func window() throws -> LowTideWindow {
        try XCTUnwrap(LowTidePlanner(curve: TideCurve(extremes: [
            TideExtreme(date: kst(2027, 1, 1, 15), level: 800, kind: .high),
            TideExtreme(date: kst(2027, 1, 1, 21), level: 100, kind: .low),
            TideExtreme(date: kst(2027, 1, 2, 3), level: 800, kind: .high),
        ]), options: .init()).windows().first)
    }

    func testFourAlertsInOrder() throws {
        let w = try window()
        let alerts = SessionNotifier.alerts(for: w, station: .defaultStation, now: kst(2027, 1, 1, 18))
        XCTAssertEqual(alerts.map(\.id), ["low", "minus30", "minus15", "deadline"])
        XCTAssertEqual(alerts.map(\.date), [w.low.date, w.exitDeadline - 1800, w.exitDeadline - 900, w.exitDeadline])
    }

    func testPastMomentsAreSkipped() throws {
        let w = try window()
        XCTAssertEqual(SessionNotifier.alerts(for: w, station: .defaultStation, now: w.exitDeadline - 1000).map(\.id), ["minus15", "deadline"])
    }

    func testEmergencyNumberFollowsTheCountry() throws {
        let w = try window()
        let korea = SessionNotifier.alerts(for: w, station: .korea[0], now: .distantPast).last?.body ?? ""
        let japan = SessionNotifier.alerts(for: w, station: .japan[0], now: .distantPast).last?.body ?? ""
        XCTAssertTrue(korea.contains("119"), korea)
        XCTAssertTrue(japan.contains("118"), japan)
    }
}

/// 금어기: 날짜에 맞는 종만 금어기로 보인다.
final class ClosedSeasonTests: XCTestCase {
    func testClosedOnTheDay() {
        XCTAssertEqual(Set(RuleBook.closed(on: kst(2027, 7, 1)).map(\.name)), ["낙지", "주꾸미", "꽃게", "키조개", "해삼"])
        XCTAssertFalse(RuleBook.closed(on: kst(2027, 9, 1)).contains { $0.name == "주꾸미" })
    }

    func testSeasonAcrossNewYear() {
        XCTAssertTrue(RuleBook.closed(on: kst(2027, 1, 31)).contains { $0.name == "톳" })
        XCTAssertFalse(RuleBook.closed(on: kst(2027, 2, 1)).contains { $0.name == "톳" })
    }
}

final class TranslationTests: XCTestCase {
    /// 코드가 이름으로 찾아 쓰는 글은 빌드가 빠진 번역을 못 잡는다.
    func testNamesAndRulesAreInEnglish() throws {
        let path = try XCTUnwrap(Bundle.main.path(forResource: "en", ofType: "lproj"))
        let english = try XCTUnwrap(Bundle(path: path))
        let keys = Station.all.map(\.name) + ForageCategory.allCases.map(\.rawValue)
            + RuleBook.rules.flatMap { [$0.name, $0.sizeRule, $0.regionalNote].compactMap { $0 } }
        for key in keys {
            let text = english.localizedString(forKey: key, value: nil, table: nil)
            XCTAssertNil(text.range(of: "[가-힣]", options: .regularExpression), key)
        }
    }
}
