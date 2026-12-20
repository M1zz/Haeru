import SwiftUI

struct SettingsView: View {
    @Environment(AppStore.self) private var store
    @State private var keyDraft = ""
    @State private var showingStationPicker = false

    var body: some View {
        @Bindable var store = store
        NavigationStack {
            Form {
                Section("기준항") {
                    Button {
                        showingStationPicker = true
                    } label: {
                        LabeledContent("기준항", value: store.station.name)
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
                }

                Section {
                    SecureField("일반 인증키 (Decoding)", text: $keyDraft)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    Button("저장하고 불러오기") {
                        store.apiKey = keyDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                    }
                    .disabled(keyDraft.trimmingCharacters(in: .whitespacesAndNewlines) == store.apiKey)
                    if !store.isDemo {
                        Button("인증키 지우기 (데모로 전환)", role: .destructive) {
                            keyDraft = ""
                            store.apiKey = ""
                        }
                    }
                    if let url = URL(string: "https://www.data.go.kr/data/15156018/openapi.do") {
                        Link("공공데이터포털에서 인증키 받기", destination: url)
                    }
                } header: {
                    Text("조석 예보 데이터")
                } footer: {
                    Text(store.isDemo
                         ? "인증키가 없어서 지금은 데모 데이터를 보여주고 있어요. ‘국립해양조사원_조석예보(고, 저조)’를 활용신청하면 키를 받을 수 있어요."
                         : "국립해양조사원 조석예보(고·저조)를 쓰고 있어요. 받은 예보는 기기에 저장해 다시 요청하지 않아요.")
                }

                Section("앱 정보") {
                    LabeledContent("버전", value: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "-")
                    Text("해루는 예보 기반 참고 도구예요. 실제 물때는 기상·지형에 따라 달라질 수 있고, 안전과 법규 준수의 최종 책임은 이용자에게 있어요.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Text("조석 데이터 출처: 해양수산부 국립해양조사원 (공공누리 제1유형)")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("설정")
            .onAppear { keyDraft = store.apiKey }
            .sheet(isPresented: $showingStationPicker) { StationPickerView() }
        }
    }
}

struct StationPickerView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""

    private var filtered: [Station] {
        query.isEmpty ? Station.all : Station.all.filter { $0.name.contains(query) }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button {
                        Task {
                            await store.useNearestStation()
                            dismiss()
                        }
                    } label: {
                        Label("내 위치에서 가까운 기준항", systemImage: "location.fill")
                    }
                } footer: {
                    Text("물때는 기준항 예보를 써요. 실제 갯벌은 기준항과 시간이 조금 다를 수 있어요.")
                }
                Section {
                    ForEach(filtered) { station in
                        Button {
                            store.station = station
                            dismiss()
                        } label: {
                            HStack {
                                Text(station.name).foregroundStyle(.primary)
                                Spacer()
                                if station == store.station {
                                    Image(systemName: "checkmark").foregroundStyle(.tint)
                                }
                            }
                        }
                    }
                }
            }
            .searchable(text: $query, prompt: "지역 이름")
            .navigationTitle("기준항 선택")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("닫기") { dismiss() }
                }
            }
        }
    }
}

struct SafetyNoticeView: View {
    let onAccept: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Spacer()
            Image(systemName: "moon.haze.fill")
                .font(.system(size: 48))
                .foregroundStyle(.tint)
            Text("해루는 판단을 돕는 도구예요")
                .font(.title.bold())
            VStack(alignment: .leading, spacing: 12) {
                Label("철수 마감은 기준항 예보로 계산한 추정치예요. 갯벌 지형에 따라 물이 더 빨리 찰 수 있어요.", systemImage: "clock.badge.exclamationmark")
                Label("금어기·금지체장은 지역마다 달라요. 최신 지자체 고시를 확인하세요.", systemImage: "checklist")
                Label("마을어장·양식장 안에서는 채취하지 마세요.", systemImage: "hand.raised.fill")
                Label("고립되면 해양경찰 122로 바로 신고하세요.", systemImage: "phone.fill")
            }
            .font(.body)
            Spacer()
            Button(action: onAccept) {
                Text("이해했어요").bold().frame(maxWidth: .infinity).padding(.vertical, 8)
            }
            .buttonStyle(.borderedProminent)
        }
        .padding(24)
    }
}
