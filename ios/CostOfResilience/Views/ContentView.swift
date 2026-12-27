import SwiftUI

struct ContentView: View {
    @Environment(Tour.self) private var tour
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var isWide = false

    var body: some View {
        HStack(spacing: 0) {
            NavigationStack {
                ScenarioView(resultsPlacement: resultsPlacement)
            }
            if isWide {
                ScrollView {
                    VStack(alignment: .leading, spacing: 28) {
                        ResultsPanel()
                            .dimmedByTour(tour, unless: .results)
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Cost vs availability").font(.headline)
                            CostChart()
                        }
                        .dimmedByTour(tour, unless: .results)
                    }
                    .padding()
                }
                .frame(width: 340)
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
