import AppIntents
import Foundation

/// "다음 간조 언제야?"에 앱을 열지 않고 답한다.
struct NextLowTideIntent: AppIntent {
    static let title: LocalizedStringResource = "Next Low Tide"
    static let description = IntentDescription("Tells the next low tide at your station and when to leave the flat.")

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
        let store = AppStore()
        // The safety notice comes first here too.
        guard store.hasAcceptedNotice else {
            return .result(value: "", dialog: "Open the app and read the safety notice first.")
        }
        await store.refresh()
        guard let window = store.currentOrNextWindow() else {
            return .result(value: "", dialog: "I couldn't find the next low tide. Open the app to check.")
        }
        let low = Formatters.dayTime.string(from: window.low.date)
        let leave = Formatters.time.string(from: window.exitDeadline)
        return .result(
            value: low,
            dialog: "The next low tide at \(store.station.displayName) is \(low). Leave by \(leave). This is an estimate, so head back early."
        )
    }
}

struct HaeruShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: NextLowTideIntent(),
            phrases: ["When is the next low tide in \(.applicationName)"],
            shortTitle: "Next Low Tide",
            systemImageName: "water.waves.and.arrow.down"
        )
    }
}
