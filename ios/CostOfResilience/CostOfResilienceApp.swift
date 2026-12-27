import SwiftUI

@main
struct CostOfResilienceApp: App {
    @State private var store: ScenarioStore
    @State private var tour: Tour
    @State private var showsSplash = true

    init() {
        var defaults = UserDefaults.standard
        #if DEBUG
        // UI tests start from a clean scenario without touching the real one.
        if let suite = ProcessInfo.processInfo.environment["SCENARIO_SUITE"] {
            defaults = UserDefaults(suiteName: suite) ?? defaults
        }
        #endif
        _store = State(initialValue: ScenarioStore(defaults: defaults))
        _tour = State(initialValue: Tour(defaults: defaults))
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(store)
                .environment(tour)
                .overlay {
                    if showsSplash {
                        SplashView {
                            showsSplash = false
                            withAnimation { tour.startIfNeeded() }
                        }
                    }
                }
                .preferredColorScheme(.dark)
        }
    }
}
