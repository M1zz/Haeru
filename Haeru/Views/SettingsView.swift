import LeeoKit
import SwiftUI

struct SettingsView: View {
    @Environment(AppStore.self) private var store
    @State private var showingStationPicker = false

    var body: some View {
        @Bindable var store = store
        NavigationStack {
            Form {
                Section("기준항") {
                    Button {
                        showingStationPicker = true
                    } label: {
                        LabeledContent("기준항", value: store.station.displayName)
                    }
                }

                Section {
                    Picker("안전 여유", selection: $store.safetyMarginMinutes) {
                        ForEach([15, 30, 45, 60], id: \.self) { Text("\($0)분").tag($0) }
                    }
                    Picker("판정 기준", selection: $store.strictness) {
                        ForEach(Strictness.allCases) { Text($0.label).tag($0) }
                    }
                    Toggle("낮 간조도 보기", isOn: $store.includeDaytime)
                } header: {
                    Text("판단 기준")
                } footer: {
                    Text("안전 여유는 해안에서 멀리 들어갈수록 길게 잡으세요. ‘보수적’은 물이 덜 찬 시점을 철수 기준으로 잡아요.")
                        .font(.body)
                }

                Section {
                    NavigationLink(LeeoRoadmapText.entry) { LeeoRoadmapView<HaeruSpec>() }
                    LeeoSupportSection<HaeruSpec>()
                }

                Section("앱 정보") {
                    Text("해루는 예보 기반 참고 도구예요. 실제 물때는 기상·지형에 따라 달라질 수 있고, 안전과 법규 준수의 최종 책임은 이용자에게 있어요.")
                        .font(.body)
                        .foregroundStyle(.secondary)
                    Text("조석 데이터 출처: 해양수산부 국립해양조사원 (공공누리 제1유형), 일본은 기상청(気象庁) 조석표")
                        .font(.body)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("설정")
            .sheet(isPresented: $showingStationPicker) { StationPickerView() }
        }
    }
}

struct SafetyNoticeView: View {
    let onAccept: () -> Void

    var body: some View {
        ScrollView {
        VStack(alignment: .leading, spacing: 20) {
            Image(systemName: "moon.haze.fill")
                .font(.system(size: 48))
                .foregroundStyle(.tint)
            Text("해루는 판단을 돕는 도구예요")
                .font(.title.bold())
            VStack(alignment: .leading, spacing: 12) {
                Label("철수 마감은 기준항 예보로 계산한 추정치예요. 갯벌 지형에 따라 물이 더 빨리 찰 수 있어요.", systemImage: "clock.badge.exclamationmark")
                Label("금어기·금지체장은 지역마다 달라요. 최신 지자체 고시를 확인하세요.", systemImage: "checklist")
                Label("마을어장·양식장 안에서는 채취하지 마세요.", systemImage: "hand.raised.fill")
                Label("고립되면 한국은 119, 일본은 118로 바로 신고하세요.", systemImage: "phone.fill")
            }
            .font(.body)
        }
        .padding(24)
        .padding(.top, 24)
        }
        .safeAreaInset(edge: .bottom) {
            Button(action: onAccept) {
                Text("이해했어요").bold().frame(maxWidth: .infinity).padding(.vertical, 8)
            }
            .buttonStyle(.borderedProminent)
            .padding(24)
        }
    }
}
