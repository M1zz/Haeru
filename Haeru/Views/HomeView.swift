import SwiftUI
import UIKit

struct HomeView: View {
    @Environment(AppStore.self) private var store
    @State private var showingStationPicker = false

    var body: some View {
        NavigationStack {
            TimelineView(.periodic(from: .now, by: 60)) { context in
                let now = context.date
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        stationHeader

                        if store.loadedWithDemoData { DemoBanner() }
                        if let message = store.errorMessage { ErrorBanner(message: message) }

                        if let session = store.activeSession {
                            ActiveSessionCard(session: session, now: now)
                        }

                        NowCard(now: now)

                        ClosedSpeciesStrip(now: now)

                        weekSection(now: now)

                        Text("철수 마감은 \(store.station.name) 기준항 예보로 계산한 추정치예요. 실제 갯벌은 지형·갯골·바람에 따라 더 빨리 물이 찰 수 있으니 항상 여유 있게 나오세요.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .padding(.top, 8)
                    }
                    .padding()
                }
                .refreshable { await store.refresh() }
            }
            .navigationTitle("해루")
            .navigationDestination(for: LowTideWindow.self) { window in
                WindowDetailView(window: window)
            }
            .sheet(isPresented: $showingStationPicker) {
                StationPickerView()
            }
        }
    }

    private var stationHeader: some View {
        Button {
            showingStationPicker = true
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "mappin.and.ellipse")
                VStack(alignment: .leading, spacing: 2) {
                    Text("기준항").font(.caption).foregroundStyle(.secondary)
                    Text(store.station.name).font(.title3.bold())
                }
                Spacer()
                if store.isLoading { ProgressView() }
                Image(systemName: "chevron.down").foregroundStyle(.secondary)
            }
            .padding()
            .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 16))
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func weekSection(now: Date) -> some View {
        let windows = store.upcomingWindows(now: now)
        VStack(alignment: .leading, spacing: 10) {
            Text(store.includeDaytime ? "이번 주 갯벌 나가기 좋은 때" : "이번 주 해루질 좋은 밤")
                .font(.headline)
            if windows.isEmpty && !store.isLoading {
                Text(store.extremes.isEmpty
                     ? "아직 예보를 불러오지 못했어요. 아래로 당겨 새로고침하세요."
                     : "앞으로 7일 안에 밤 간조가 없어요. 설정에서 낮 간조를 포함할 수 있어요.")
                    .foregroundStyle(.secondary)
            }
            ForEach(windows) { window in
                NavigationLink(value: window) {
                    WindowCard(window: window, now: now)
                }
                .buttonStyle(.plain)
            }
        }
    }
}

// MARK: - Cards

struct WindowCard: View {
    let window: LowTideWindow
    let now: Date

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(LowTidePlanner.nightLabel(for: window.low.date))
                    .font(.headline)
                Spacer()
                ExposureBadge(grade: window.exposure)
            }
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("\(Formatters.time.string(from: window.workableStart)) ~ \(Formatters.time.string(from: window.exitDeadline))")
                    .font(.title2.monospacedDigit().bold())
                Text("가능").foregroundStyle(.secondary)
            }
            HStack(spacing: 14) {
                Label("간조 \(Formatters.time.string(from: window.low.date))", systemImage: "arrow.down.to.line")
                Label("철수 마감 \(Formatters.time.string(from: window.exitDeadline))", systemImage: "figure.walk.departure")
                    .foregroundStyle(.red)
            }
            .font(.subheadline)
            if window.workableStart <= now && now < window.exitDeadline {
                Text("지금 가능한 시간이에요 · 마감까지 \(Formatters.duration(window.exitDeadline.timeIntervalSince(now)))")
                    .font(.footnote.bold())
                    .foregroundStyle(.tint)
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 16).fill(Color(.secondarySystemBackground)))
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(window.exposure == .deep ? Color.accentColor : .clear, lineWidth: 2)
        )
    }
}

struct ExposureBadge: View {
    let grade: ExposureGrade

    var body: some View {
        Label(grade.label, systemImage: grade.symbol)
            .font(.caption.bold())
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(color.opacity(0.18), in: Capsule())
            .foregroundStyle(color)
    }

    private var color: Color {
        switch grade {
        case .deep: return .accentColor
        case .normal: return .blue
        case .shallow: return .gray
        }
    }
}

struct NowCard: View {
    @Environment(AppStore.self) private var store
    let now: Date

    var body: some View {
        let curve = store.curve
        VStack(alignment: .leading, spacing: 8) {
            Text("지금 바다").font(.caption).foregroundStyle(.secondary)
            if let phase = curve.phase(at: now) {
                Text(phase.label).font(.title3.bold())
                HStack(spacing: 16) {
                    if let low = curve.nextExtreme(after: now, kind: .low) {
                        Label("다음 간조 \(Formatters.dayTime.string(from: low.date))", systemImage: "arrow.down")
                    }
                    if let high = curve.nextExtreme(after: now, kind: .high) {
                        Label("다음 만조 \(Formatters.time.string(from: high.date))", systemImage: "arrow.up")
                    }
                }
                .font(.subheadline)
                .foregroundStyle(.secondary)
            } else {
                Text("예보를 불러오는 중이에요").foregroundStyle(.secondary)
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 16).fill(Color(.secondarySystemBackground)))
    }
}

struct ClosedSpeciesStrip: View {
    let now: Date

    var body: some View {
        let closed = RuleBook.closed(on: now)
        if !closed.isEmpty {
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "exclamationmark.octagon.fill").foregroundStyle(.orange)
                VStack(alignment: .leading, spacing: 2) {
                    Text("오늘 금어기").font(.subheadline.bold())
                    Text(closed.map(\.name).joined(separator: " · "))
                        .font(.subheadline)
                    Text("‘금어기·체장’ 탭에서 지역별 차이를 확인하세요.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
            .padding()
            .background(Color.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 16))
        }
    }
}

struct ActiveSessionCard: View {
    @Environment(AppStore.self) private var store
    let session: ActiveSession
    let now: Date

    var body: some View {
        let remaining = session.exitDeadline.timeIntervalSince(now)
        let urgent = remaining < 30 * 60
        VStack(alignment: .leading, spacing: 10) {
            Text("갯벌에 있어요 · \(session.stationName) 기준")
                .font(.caption.bold())
                .foregroundStyle(.white.opacity(0.85))
            if remaining > 0 {
                Text("철수까지 \(Formatters.duration(remaining))")
                    .font(.largeTitle.bold().monospacedDigit())
                    .foregroundStyle(.white)
            } else {
                Text("철수 마감이 지났어요")
                    .font(.title.bold())
                    .foregroundStyle(.white)
                Text("지금 바로 육지로 이동하세요. 위급하면 해양경찰 122")
                    .foregroundStyle(.white)
            }
            Text("마감 \(Formatters.time.string(from: session.exitDeadline)) · 간조 \(Formatters.time.string(from: session.lowTime))")
                .foregroundStyle(.white.opacity(0.9))
            Button {
                store.endSession()
            } label: {
                Text("육지로 나왔어요").bold().frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(.white)
            .foregroundStyle(urgent ? Color.red : Color.black)
        }
        .padding()
        .background(RoundedRectangle(cornerRadius: 20).fill(urgent ? Color.red : Color.indigo))
    }
}

struct DemoBanner: View {
    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: 2) {
                Text("데모 데이터예요 · 실제 바다에서 쓰면 안 돼요").bold()
                Text("설정에서 공공데이터포털 인증키를 넣으면 국립해양조사원 예보로 바뀌어요.")
                    .font(.caption)
            }
        } icon: {
            Image(systemName: "exclamationmark.triangle.fill")
        }
        .foregroundStyle(.black)
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.yellow, in: RoundedRectangle(cornerRadius: 16))
    }
}

struct ErrorBanner: View {
    let message: String

    var body: some View {
        Label(message, systemImage: "wifi.exclamationmark")
            .font(.subheadline)
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.red.opacity(0.12), in: RoundedRectangle(cornerRadius: 16))
    }
}
