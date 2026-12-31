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

    /// Launching with `-tab 1` opens that tab: used to take store screenshots.
    @State private var tab = UserDefaults.standard.integer(forKey: "tab")

    var body: some View {
        TabView(selection: $tab) {
            HomeView()
                .tabItem { Label("이번 주", systemImage: "moon.stars") }.tag(0)
            RulesView()
                .tabItem { Label("금어기·체장", systemImage: "checklist") }.tag(1)
            SettingsView()
                .tabItem { Label("설정", systemImage: "gearshape") }.tag(2)
        }
        .sheet(isPresented: Binding(get: { !store.hasAcceptedNotice }, set: { _ in })) {
            SafetyNoticeView { store.hasAcceptedNotice = true }
                .interactiveDismissDisabled()
        }
    }
}
