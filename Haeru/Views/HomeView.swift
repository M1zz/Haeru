import SwiftUI
import UIKit

struct HomeView: View {
    @Environment(AppStore.self) private var store
    @State private var showingStationPicker = UserDefaults.standard.string(forKey: "open") == "stations"
    @State private var path: [LowTideWindow] = []

    var body: some View {
        NavigationStack(path: $path) {
            TimelineView(.periodic(from: .now, by: 60)) { context in
                let now = context.date
                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(alignment: .leading, spacing: 16) {
                            hero

                            stationHeader

                            if let message = store.errorMessage { ErrorBanner(message: message) }

                            if let session = store.activeSession {
                                ActiveSessionCard(session: session, now: now)
                            }

                            NowCard(now: now)

                            if store.station.country == .japan {
                                JapanRulesStrip()
                            } else {
                                ClosedSpeciesStrip(now: now)
                            }

                            weekSection(now: now).id("week")

                            Text("철수 마감은 \(store.station.displayName) 기준항 예보로 계산한 추정치예요. 실제 갯벌은 지형·갯골·바람에 따라 더 빨리 물이 찰 수 있으니 항상 여유 있게 나오세요.")
                                .font(.body)
                                .foregroundStyle(.white.opacity(0.8))
                                .padding(.top, 8)
                        }
                        .padding()
                        .environment(\.colorScheme, .dark)
                    }
                    .refreshable { await store.refresh() }
                    .background { CoastBackdrop() }
                    // Launching with `-open week` starts at the list of nights: used to take store screenshots.
                    .task { if UserDefaults.standard.string(forKey: "open") == "week" { proxy.scrollTo("week", anchor: .top) } }
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: LowTideWindow.self) { window in
                WindowDetailView(window: window)
            }
            .sheet(isPresented: $showingStationPicker) {
                StationPickerView()
            }
            .onChange(of: store.lastUpdated, initial: true) {
                // Launching with `-open night` shows the first night: used to take store screenshots.
                if UserDefaults.standard.string(forKey: "open") == "night", path.isEmpty { path = Array(store.upcomingWindows().prefix(1)) }
            }
        }
    }

    /// 사진의 하늘과 수평선이 보이도록 위를 비워 두고 제목만 얹는다.
    private var hero: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("해루")
                .font(.system(size: 44, weight: .heavy, design: .rounded))
            Text("물 빠지는 밤, 안전하게 나오는 시간")
                .font(.body.weight(.medium))
                .opacity(0.9)
        }
        .foregroundStyle(.white)
        .shadow(color: .black.opacity(0.45), radius: 8, y: 2)
        .padding(.top, 96)
        .padding(.bottom, 4)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    private var stationHeader: some View {
        Button {
            showingStationPicker = true
        } label: {
            HStack(spacing: 12) {
                StationThumbnail(station: store.station, side: 48)
                VStack(alignment: .leading, spacing: 2) {
                    Text("기준항").font(.body).foregroundStyle(.secondary)
                    Text(store.station.displayName).font(.title3.bold())
                }
                Spacer()
                if store.isLoading { ProgressView() }
                Image(systemName: "chevron.down").foregroundStyle(.secondary)
            }
            .padding()
            .glassCard()
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func weekSection(now: Date) -> some View {
        let windows = store.upcomingWindows(now: now)
        VStack(alignment: .leading, spacing: 10) {
            Text(store.includeDaytime ? "이번 주 갯벌 나가기 좋은 때" : "이번 주 해루질 좋은 밤")
                .font(.headline)
            if !windows.isEmpty { TidePictureLegend() }
            if windows.isEmpty && !store.isLoading {
                Text(store.extremes.isEmpty
                     ? "아직 예보를 불러오지 못했어요. 아래로 당겨 새로고침하세요."
                     : "앞으로 7일 안에 밤 간조가 없어요. 설정에서 낮 간조를 포함할 수 있어요.")
                    .foregroundStyle(.secondary)
            }
            ForEach(windows) { window in
                NavigationLink(value: window) {
                    WindowCard(window: window, now: now, curve: store.curve)
                }
                .buttonStyle(.plain)
            }
        }
    }
}

// MARK: - Backdrop

/// 간조 때의 갯골과 노을. 글자가 읽히도록 아래로 갈수록 어둡게 덮는다.
/// 사진: Carmen Bubar, 미국 국립공원청 Olympic National Park (public domain).
/// https://commons.wikimedia.org/wiki/File:Scenic_sunset_ruby_beach_coast_c_bubar_march_04-2015_(17106082747).jpg
struct CoastBackdrop: View {
    var body: some View {
        Color.black
            .overlay {
                Image("Coast")
                    .resizable()
                    .scaledToFill()
            }
            .overlay {
                LinearGradient(
                    stops: [
                        .init(color: .black.opacity(0.10), location: 0),
                        .init(color: .black.opacity(0.35), location: 0.35),
                        .init(color: .black.opacity(0.65), location: 1),
                    ],
                    startPoint: .top, endPoint: .bottom
                )
            }
            .clipped()
            .ignoresSafeArea()
            .accessibilityHidden(true)
    }
}

private extension View {
    /// 사진 위에 얹는 카드. 뒤의 바다가 비쳐 보인다.
    func glassCard() -> some View {
        background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(.white.opacity(0.14), lineWidth: 1))
    }
}

// MARK: - Cards

struct WindowCard: View {
    let window: LowTideWindow
    let now: Date
    let curve: TideCurve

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
            // 간조 앞뒤 4시간 반: 물이 빠지고 갯벌이 드러났다가 다시 차는 모습.
            TidePicture(
                curve: curve,
                start: window.low.date.addingTimeInterval(-4.5 * 3600),
                end: window.low.date.addingTimeInterval(4.5 * 3600),
                windows: [window],
                now: now,
                markers: [
                    .init(date: window.workableStart, color: .white),
                    .init(date: window.low.date, color: .accentColor),
                    .init(date: window.exitDeadline, color: TidePicture.leave),
                ]
            )
            .frame(height: 100)
            HStack(alignment: .top) {
                moment("들어가기", window.workableStart, .white)
                moment("간조", window.low.date, .accentColor)
                moment("철수 마감", window.exitDeadline, TidePicture.leave)
            }
            if window.workableStart <= now && now < window.exitDeadline {
                Text("지금 가능한 시간이에요 · 마감까지 \(Formatters.duration(window.exitDeadline.timeIntervalSince(now)))")
                    .font(.body.bold())
                    .foregroundStyle(.tint)
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard()
        .accessibilityElement(children: .combine)
        .accessibilityValue("간조 \(Formatters.time.string(from: window.low.date)), 철수 마감 \(Formatters.time.string(from: window.exitDeadline))")
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(window.exposure == .deep ? Color.accentColor : .clear, lineWidth: 2)
        )
    }

    private func moment(_ title: LocalizedStringKey, _ date: Date, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).foregroundStyle(.secondary)
            Text(Formatters.time.string(from: date)).font(.body.bold().monospacedDigit()).foregroundStyle(color)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct ExposureBadge: View {
    let grade: ExposureGrade

    var body: some View {
        Label(grade.label, systemImage: grade.symbol)
            .font(.body.bold())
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
            Text("지금 바다").font(.body).foregroundStyle(.secondary)
            if let phase = curve.phase(at: now) {
                Label(phase.label, systemImage: phase == .ebb ? "arrow.down.right" : "arrow.up.right")
                    .font(.title3.bold())
                // 지금부터 하루: 물 높이가 어떻게 움직이고 갯벌이 언제 드러나는지.
                TidePicture(
                    curve: curve,
                    start: now.addingTimeInterval(-2 * 3600),
                    end: now.addingTimeInterval(22 * 3600),
                    windows: store.allWindows,
                    now: now,
                    labelsExtremes: true
                )
                .frame(height: 120)
                VStack(alignment: .leading, spacing: 6) {
                    if let low = curve.nextExtreme(after: now, kind: .low) {
                        Label("다음 간조 \(Formatters.dayTime.string(from: low.date))", systemImage: "arrow.down")
                    }
                    if let high = curve.nextExtreme(after: now, kind: .high) {
                        Label("다음 만조 \(Formatters.time.string(from: high.date))", systemImage: "arrow.up")
                    }
                }
                .font(.body)
                .foregroundStyle(.secondary)
            } else {
                Text("예보를 불러오는 중이에요").foregroundStyle(.secondary)
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard()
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
                    Text("오늘 금어기").font(.body.bold())
                    Text(closed.map(\.displayName).joined(separator: " · "))
                        .font(.body)
                    Text("‘금어기·체장’ 탭에서 지역별 차이를 확인하세요.")
                        .font(.body)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
            .padding()
            .background(Color.orange.opacity(0.14), in: RoundedRectangle(cornerRadius: 16))
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
        }
    }
}

/// 금어기·체장 데이터는 한국 법이라, 일본 기준항에서는 대신 일본의 채취 규칙을 알린다.
struct JapanRulesStrip: View {
    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.octagon.fill").foregroundStyle(.orange)
            VStack(alignment: .leading, spacing: 2) {
                Text("일본은 채취 규칙이 달라요").font(.body.bold())
                Text("대부분의 갯벌·갯바위에 어업권이 있어요. 조개잡이는 지정된 조개잡이장(潮干狩り場)에서 하고, 전복·해삼은 어디서든 잡으면 안 돼요.")
                    .font(.body)
                Text("도구·크기 제한은 현(県)마다 달라요. 이 앱의 금어기·체장은 한국 기준이에요.")
                    .font(.body)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding()
        .background(Color.orange.opacity(0.14), in: RoundedRectangle(cornerRadius: 16))
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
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
                .font(.body.bold())
                .foregroundStyle(.white.opacity(0.85))
            if remaining > 0 {
                Text("철수까지 \(Formatters.duration(remaining))")
                    .font(.largeTitle.bold().monospacedDigit())
                    .foregroundStyle(.white)
            } else {
                Text("철수 마감이 지났어요")
                    .font(.title.bold())
                    .foregroundStyle(.white)
                Text("지금 바로 육지로 이동하세요. 위급하면 \(session.country.emergencyNumber)에 신고하세요.")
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

struct ErrorBanner: View {
    let message: String

    var body: some View {
        Label(message, systemImage: "exclamationmark.triangle")
            .font(.body)
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.red.opacity(0.12), in: RoundedRectangle(cornerRadius: 16))
    }
}
