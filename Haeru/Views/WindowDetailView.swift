import SwiftUI
import UIKit
import Charts
import LeeoKit

struct WindowDetailView: View {
    @Environment(AppStore.self) private var store
    let window: LowTideWindow

    /// 미리 써 보기: 나올 시각 보내기. 정식으로 낼 때 스위치를 지운다.
    @AppStorage(LeeoPreview.key("plan.share")) private var sharesPlan = false
    @State private var notificationDenied = false
    @State private var showingRawTable = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    Text(LowTidePlanner.nightLabel(for: window.low.date)).font(.title2.bold())
                    Spacer()
                    ExposureBadge(grade: window.exposure)
                }

                HStack(spacing: 12) {
                    BigTime(title: "들어가기", date: window.workableStart, color: .primary)
                    BigTime(title: "간조", date: window.low.date, color: .accentColor)
                    BigTime(title: "철수 마감", date: window.exitDeadline, color: .red)
                }

                TideChartView(window: window, curve: store.curve)
                    .frame(height: 220)

                sessionButton

                if sharesPlan {
                    ShareLink(item: window.plan(near: store.station)) {
                        Label("나올 시각 보내기", systemImage: "paperplane")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                    }
                    .buttonStyle(.bordered)
                }

                SafetyChecklist(country: store.station.country)

                DisclosureGroup(isExpanded: $showingRawTable) {
                    rawTable.padding(.top, 8)
                } label: {
                    Text("자세히 보기 · 물때표").font(.headline)
                }
                .padding()
                .background(RoundedRectangle(cornerRadius: 16).fill(Color(.secondarySystemBackground)))
            }
            .padding()
        }
        .navigationBarTitleDisplayMode(.inline)
        .alert("알림이 꺼져 있어요", isPresented: $notificationDenied) {
            Button("설정 열기") {
                if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
            }
            Button("닫기", role: .cancel) {}
        } message: {
            Text("철수 알림을 받으려면 설정에서 해루 알림을 허용해주세요. 화면 카운트다운은 계속 보여드려요.")
        }
    }

    @ViewBuilder
    private var sessionButton: some View {
        if store.activeSession?.lowTime == window.low.date {
            Label("이 간조에 철수 알림이 켜져 있어요", systemImage: "bell.badge.fill")
                .font(.headline)
                .foregroundStyle(.tint)
        } else {
            Button {
                Task {
                    let granted = await store.startSession(for: window)
                    if !granted { notificationDenied = true }
                }
            } label: {
                Label("들어가요 · 철수 알림 켜기", systemImage: "bell.and.waves.left.and.right")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            Text("간조, 마감 30분 전, 15분 전, 마감 시각에 알려드려요.")
                .font(.body)
                .foregroundStyle(.secondary)
        }
    }

    private var rawTable: some View {
        VStack(alignment: .leading, spacing: 8) {
            let rows: [TideExtreme] = [window.previousHigh, window.low, window.nextHigh].compactMap { $0 }
            ForEach(rows) { extreme in
                HStack {
                    Text(extreme.kind == .high ? "만조" : "간조")
                        .bold()
                    Text(Formatters.dayTime.string(from: extreme.date)).monospacedDigit()
                    Spacer()
                    Text(Formatters.level(extreme.level)).monospacedDigit()
                }
            }
            Divider()
            Text("작업 가능 기준: 간조 + 들물 조차의 \(Int(store.strictness.workableFraction * 100))% (\(Formatters.level(window.thresholdLevel)))")
            Text("기준 수위 도달 \(Formatters.time.string(from: window.floodThresholdTime)) − 안전 여유 \(store.safetyMarginMinutes)분 = 철수 마감 \(Formatters.time.string(from: window.exitDeadline))")
            Text("출처: \(store.station.country.sourceName), \(store.station.displayName) 기준항")
                .foregroundStyle(.secondary)
        }
        .font(.body)
    }
}

struct BigTime: View {
    let title: LocalizedStringKey
    let date: Date
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.body).foregroundStyle(.secondary)
            Text(Formatters.time.string(from: date))
                .font(.title2.bold().monospacedDigit())
                .foregroundStyle(color)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 14).fill(Color(.secondarySystemBackground)))
    }
}

struct TideChartView: View {
    let window: LowTideWindow
    let curve: TideCurve

    private struct Point: Identifiable {
        let date: Date
        let level: Double
        var id: Date { date }
    }

    var body: some View {
        let start = window.previousHigh?.date ?? window.low.date.addingTimeInterval(-6 * 3600)
        let end = window.nextHigh.date
        let points = curve.samples(from: start, to: end).map { Point(date: $0.date, level: $0.level) }

        Chart {
            RectangleMark(
                xStart: .value("시작", window.workableStart),
                xEnd: .value("마감", window.exitDeadline)
            )
            .foregroundStyle(Color.accentColor.opacity(0.12))

            ForEach(points) { point in
                AreaMark(x: .value("시각", point.date), y: .value("조위", point.level))
                    .foregroundStyle(.linearGradient(colors: [.blue.opacity(0.35), .blue.opacity(0.05)], startPoint: .top, endPoint: .bottom))
                LineMark(x: .value("시각", point.date), y: .value("조위", point.level))
                    .foregroundStyle(.blue)
            }

            RuleMark(y: .value("작업 기준", window.thresholdLevel))
                .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                .foregroundStyle(.secondary)

            RuleMark(x: .value("철수 마감", window.exitDeadline))
                .foregroundStyle(.red)
                .annotation(position: .top, alignment: .leading) {
                    Text("철수").font(.body.bold()).foregroundStyle(.red)
                }

            if Date.now > start && Date.now < end {
                RuleMark(x: .value("지금", Date.now))
                    .foregroundStyle(.orange)
                    .annotation(position: .top) {
                        Text("지금").font(.body).foregroundStyle(.orange)
                    }
            }
        }
        .chartXAxis {
            AxisMarks(values: .stride(by: .hour, count: 3)) { value in
                AxisGridLine()
                AxisValueLabel {
                    if let date = value.as(Date.self) { Text(Formatters.time.string(from: date)).font(.body) }
                }
            }
        }
        .chartYAxis(.hidden)
    }
}

struct SafetyChecklist: View {
    let country: Country

    private var items: [(String, LocalizedStringKey)] { [
        ("person.2.fill", "혼자 들어가지 말고, 들어간다고 누군가에게 알려두세요."),
        ("flashlight.on.fill", "헤드랜턴·여분 배터리, 방수 팩에 넣은 휴대폰을 챙기세요."),
        ("water.waves", "갯골(물길)은 물이 가장 먼저 차요. 건너온 길을 기억하세요."),
        ("cloud.fog.fill", "안개가 끼면 방향을 잃기 쉬워요. 바로 철수하세요."),
        ("phone.fill", "고립되면 바로 \(country.emergencyNumber)에 신고하세요."),
    ] }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("나가기 전에").font(.headline)
            ForEach(items.indices, id: \.self) { index in
                Label(items[index].1, systemImage: items[index].0).font(.body)
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 16).fill(Color(.secondarySystemBackground)))
    }
}
