import SwiftUI

@main
struct HaeruApp: App {
    @State private var store = AppStore()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .task { await store.refresh() }
        }
    }
}

struct RootView: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        TabView {
            HomeView()
                .tabItem { Label("이번 주", systemImage: "moon.stars") }
            RulesView()
                .tabItem { Label("금어기·체장", systemImage: "checklist") }
            SettingsView()
                .tabItem { Label("설정", systemImage: "gearshape") }
        }
        .sheet(isPresented: Binding(get: { !store.hasAcceptedNotice }, set: { _ in })) {
            SafetyNoticeView { store.hasAcceptedNotice = true }
                .interactiveDismissDisabled()
        }
    }
}
