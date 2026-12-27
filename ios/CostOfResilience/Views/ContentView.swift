import SwiftUI

struct ContentView: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var isWide = false

    var body: some View {
        HStack(spacing: 0) {
            NavigationStack {
                ScenarioView(resultsPlacement: resultsPlacement)
            }
            if isWide {
                ScrollView {
                    ResultsPanel()
                        .padding()
                }
                .frame(width: 320)
                .background(Color.brandCard.opacity(0.5))
            }
        }
        .background { Color.brandBackground.ignoresSafeArea() }
        .onGeometryChange(for: Bool.self) { $0.size.width >= 700 } action: { isWide = $0 }
    }

    private var resultsPlacement: ScenarioView.ResultsPlacement {
        if isWide { return .none }
        // At accessibility sizes a pinned panel would leave no room for the controls.
        return dynamicTypeSize.isAccessibilitySize ? .inline : .pinned
    }
}
