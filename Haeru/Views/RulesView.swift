import SwiftUI

struct RulesView: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        NavigationStack {
            TimelineView(.everyMinute) { context in
                let closed = RuleBook.closed(on: context.date)
                List {
                    if store.station.country == .japan {
                        Section {
                            Label("지금 고른 기준항은 일본이에요. 아래 금어기·금지체장은 한국 법이라 일본에서는 맞지 않아요. 일본은 현(県)마다 규칙이 다르고, 대부분의 해안에 어업권이 있어요.", systemImage: "exclamationmark.triangle.fill")
                                .font(.subheadline)
                        }
                    }
                    Section {
                        if closed.isEmpty {
                            Text("오늘 기준 금어기인 대상이 없어요.").foregroundStyle(.secondary)
                        } else {
                            ForEach(closed) { rule in
                                RuleRow(rule: rule, isClosed: true)
                            }
                        }
                    } header: {
                        Text("오늘 금어기")
                    }

                    ForEach(ForageCategory.allCases, id: \.self) { category in
                        let rules = RuleBook.rules.filter { $0.category == category }
                        if !rules.isEmpty {
                            Section(category.rawValue) {
                                ForEach(rules) { rule in
                                    RuleRow(rule: rule, isClosed: rule.isClosed(on: context.date))
                                }
                            }
                        }
                    }

                    Section {
                        Label {
                            VStack(alignment: .leading, spacing: 6) {
                                Text("마을어장·양식장은 채취 금지일 수 있어요").bold()
                                Text("어촌계가 관리하는 마을어장에서 비어업인이 채취하면 어업권 침해로 처벌받을 수 있어요. 어촌계 표지판, 부표, 줄이 보이면 들어가지 마세요. 구역 지도는 다음 버전에서 제공할 예정이에요.")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                        } icon: {
                            Image(systemName: "map").foregroundStyle(.orange)
                        }
                        Label {
                            Text("비어업인이 쓸 수 있는 도구와 채취 방법에도 제한이 있어요. 지자체 안내를 확인하세요.")
                                .font(.subheadline)
                        } icon: {
                            Image(systemName: "wrench.and.screwdriver").foregroundStyle(.orange)
                        }
                    } header: {
                        Text("구역·도구")
                    }

                    Section {
                        ForEach(RuleBook.sources, id: \.url) { source in
                            if let url = URL(string: source.url) {
                                Link(source.title, destination: url)
                            }
                        }
                        Text("\(RuleBook.verifiedOn) 확인 기준이에요. 법령과 지자체 고시는 바뀔 수 있으니 최종 판단은 최신 고시로 하세요.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    } header: {
                        Text("출처")
                    }
                }
            }
            .navigationTitle("금어기·체장")
        }
    }
}

struct RuleRow: View {
    let rule: SpeciesRule
    let isClosed: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(rule.name).font(.headline)
                Spacer()
                if isClosed {
                    Text("지금 금어기")
                        .font(.caption.bold())
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.red.opacity(0.15), in: Capsule())
                        .foregroundStyle(.red)
                }
            }
            if let season = rule.closedSeason {
                Label("금어기 \(season.label)", systemImage: "calendar.badge.exclamationmark")
                    .font(.subheadline)
            }
            if let size = rule.sizeRule {
                Label(size, systemImage: "ruler").font(.subheadline)
            }
            if let note = rule.regionalNote {
                Label(note, systemImage: "mappin.circle")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}
