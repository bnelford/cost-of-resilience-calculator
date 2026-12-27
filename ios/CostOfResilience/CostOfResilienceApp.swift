import SwiftUI

@main
struct CostOfResilienceApp: App {
    @State private var store: ScenarioStore

    init() {
        #if DEBUG
        // UI tests start from a clean scenario without touching the real one.
        if let suite = ProcessInfo.processInfo.environment["SCENARIO_SUITE"],
           let defaults = UserDefaults(suiteName: suite) {
            _store = State(initialValue: ScenarioStore(defaults: defaults))
            return
        }
        #endif
        _store = State(initialValue: ScenarioStore())
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(store)
                .preferredColorScheme(.dark)
        }
    }
}
