import SwiftUI

struct ResultsPanel: View {
    @Environment(ScenarioStore.self) private var store
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let metrics = store.scenario.metrics {
                headline(metrics)
                stats(metrics)
            } else {
                Text("Add a component to see availability and cost.")
                    .foregroundStyle(Color.brandMuted)
            }
            if let note = store.optimizerNote {
                Text(note)
                    .font(.footnote)
                    .foregroundStyle(Color.brandMuted)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("optimizer-note")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .animation(.snappy, value: store.scenario)
    }

    private func headline(_ metrics: Metrics) -> some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline))
        return layout {
            Text(Format.availability(metrics.availability))
                .font(.largeTitle.weight(.semibold))
                .monospacedDigit()
                .contentTransition(.numericText(value: metrics.availability))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .accessibilityLabel("Overall availability")
                .accessibilityValue(Format.availability(metrics.availability))
                .accessibilityIdentifier("availability")
            if !dynamicTypeSize.isAccessibilitySize { Spacer(minLength: 8) }
            Label(
                metrics.meetsTarget
                    ? "Meets \(store.scenario.target.label)"
                    : "\(Format.gap(metrics.gap)) short",
                systemImage: metrics.meetsTarget ? "checkmark.circle.fill" : "exclamationmark.triangle.fill"
            )
            .font(.footnote.weight(.medium))
            .foregroundStyle(metrics.meetsTarget ? Color.brandMint : Color.brandWarn)
            .accessibilityIdentifier("target-status")
        }
    }

    private func stats(_ metrics: Metrics) -> some View {
        let period = store.scenario.period.rawValue
        let columns = Array(
            repeating: GridItem(.flexible(), alignment: .leading),
            count: dynamicTypeSize.isAccessibilitySize ? 1 : 2
        )
        return LazyVGrid(columns: columns, alignment: .leading, spacing: 10) {
            stat("Downtime / \(period)", Format.minutes(metrics.downtimeMinutes), id: "downtime")
            stat("Downtime cost / \(period)", Format.money(metrics.downtimeCost), id: "downtime-cost")
            stat("Infra / month", Format.money(metrics.monthlyCost), id: "monthly-cost")
            stat("Infra / year", Format.money(metrics.annualCost), id: "annual-cost")
        }
    }

    private func stat(_ title: String, _ value: String, id: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title)
                .font(.caption)
                .foregroundStyle(Color.brandMuted)
            Text(value)
                .font(.body.weight(.semibold))
                .monospacedDigit()
                .contentTransition(.numericText())
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(value)
        .accessibilityIdentifier(id)
    }
}
