import Charts
import SwiftUI

struct CostChart: View {
    @Environment(ScenarioStore.self) private var store
    @State private var curve: CostCurve?
    @State private var selectedNines: Double?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let curve {
                Text(curve.takeaway)
                    .font(.subheadline)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("chart-takeaway")
                readout(curve)
                chart(curve)
                    .frame(height: 240)
                    .padding(.top, 16) // room for the target label above the plot
                    .accessibilityIdentifier("cost-chart")
                Text("Cheapest mix at each availability, up to \(Optimizer.maxReplicas) replicas each. Each gridline is 10 times the cost of the one below.")
                    .font(.caption)
                    .foregroundStyle(Color.brandMuted)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text("Add a component with a cost to compare spend and downtime.")
                    .foregroundStyle(Color.brandMuted)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .task(id: store.scenario) {
            let scenario = store.scenario
            let result = await Task.detached { CostCurve(scenario: scenario) }.value
            if !Task.isCancelled { curve = result }
        }
    }

    /// Doubles as the legend. Shows the touched point, or your own mix when nothing is touched.
    private func readout(_ curve: CostCurve) -> some View {
        let selected = selectedNines.flatMap(curve.nearest(toNines:))
        let point = selected ?? curve.current
        return VStack(alignment: .leading, spacing: 4) {
            Text("\(selected == nil ? "Your mix" : "Cheapest mix"): \(Format.availability(point.availability)), per \(store.scenario.period.rawValue)")
                .foregroundStyle(Color.brandMuted)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 14) { entries(point) }
                VStack(alignment: .leading, spacing: 4) { entries(point) }
            }
        }
        .font(.caption)
        .monospacedDigit()
    }

    @ViewBuilder
    private func entries(_ point: CostCurve.Point) -> some View {
        ForEach(CostSeries.allCases) { series in
            HStack(spacing: 5) {
                Capsule().fill(series.color).frame(width: 12, height: 3)
                Text("\(series.rawValue) \(Format.money(series.value(of: point)))")
            }
        }
    }

    private func chart(_ curve: CostCurve) -> some View {
        let target = store.scenario.target
        return Chart {
            RuleMark(x: .value("Target", -log10(1 - target.rawValue)))
                .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [6, 4]))
                .foregroundStyle(Color.brandMuted)
                .annotation(position: .top, overflowResolution: .init(x: .fit(to: .chart), y: .disabled)) {
                    Text("Target \(target.label)")
                        .font(.caption2)
                        .foregroundStyle(Color.brandMuted)
                }
            ForEach(CostSeries.allCases) { series in
                ForEach(curve.points.filter { series.value(of: $0) > 0 }) { point in
                    LineMark(
                        x: .value("Nines", point.nines),
                        y: .value("Cost", series.value(of: point)),
                        series: .value("Series", series.rawValue)
                    )
                    .foregroundStyle(series.color)
                    .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                    .accessibilityLabel("\(series.rawValue), \(Format.availability(point.availability))")
                    .accessibilityValue(Format.money(series.value(of: point)))
                }
            }
            if let selected = selectedNines.flatMap(curve.nearest(toNines:)) {
                RuleMark(x: .value("Selected", selected.nines))
                    .lineStyle(StrokeStyle(lineWidth: 1))
                    .foregroundStyle(Color.brandMuted)
            }
            marker(curve.current, label: "Your mix", color: .white)
        }
        .chartXScale(domain: ninesDomain(curve))
        .chartYScale(domain: costDomain(curve), type: .log)
        .chartXAxis {
            AxisMarks(values: wholeNines(curve)) { value in
                if let nines = value.as(Double.self) {
                    AxisGridLine().foregroundStyle(.white.opacity(0.08))
                    AxisValueLabel(anchor: .top) { Text("\(Int(nines))") }
                }
            }
        }
        .chartXAxisLabel(position: .bottom, alignment: .center) {
            Text("Nines of availability (3 = 99.9%)")
        }
        .chartYAxis {
            AxisMarks(values: decades(curve)) { value in
                AxisGridLine().foregroundStyle(.white.opacity(0.08))
                AxisValueLabel {
                    if let cost = value.as(Double.self) {
                        Text(cost, format: .currency(code: "USD").notation(.compactName).precision(.fractionLength(0...2)))
                    }
                }
            }
        }
        .chartXSelection(value: $selectedNines)
    }

    private func marker(_ point: CostCurve.Point, label: String, color: Color) -> some ChartContent {
        PointMark(x: .value("Nines", point.nines), y: .value("Cost", point.total))
            .symbol {
                Circle()
                    .fill(color)
                    .frame(width: 10, height: 10)
                    .padding(2)
                    .background(Color.brandCard, in: .circle)
            }
            .annotation(position: .topTrailing, spacing: 0, overflowResolution: .init(x: .fit(to: .chart), y: .fit(to: .chart))) {
                Text(label).font(.caption2.weight(.semibold))
            }
            .accessibilityLabel("\(label), \(Format.availability(point.availability))")
            .accessibilityValue(Format.money(point.total))
    }

    private func ninesDomain(_ curve: CostCurve) -> ClosedRange<Double> {
        let values = curve.points.map(\.nines) + [curve.current.nines, -log10(1 - store.scenario.target.rawValue)]
        return (values.min()! - 0.2)...(values.max()! + 0.2)
    }

    /// At most seven labels, so they never run together.
    private func wholeNines(_ curve: CostCurve) -> [Double] {
        let domain = ninesDomain(curve)
        let first = domain.lowerBound.rounded(.up), last = domain.upperBound.rounded(.down)
        guard first <= last else { return [] }
        return Array(stride(from: first, through: last, by: max(1, ((last - first) / 6).rounded(.up))))
    }

    private func costDomain(_ curve: CostCurve) -> ClosedRange<Double> {
        let decades = decades(curve)
        guard let low = decades.first, let high = decades.last, low < high else { return 1...10 }
        return low...high
    }

    private func decades(_ curve: CostCurve) -> [Double] {
        let costs = (curve.points + [curve.current]).flatMap { [$0.infra, $0.downtime, $0.total] }.filter { $0 > 0 }
        guard let low = costs.min(), let high = costs.max() else { return [] }
        return (Int(log10(low).rounded(.down))...Int(log10(high).rounded(.up))).map { pow(10, Double($0)) }
    }
}

private enum CostSeries: String, CaseIterable, Identifiable {
    case infra = "Infra", downtime = "Downtime", total = "Total"

    var id: Self { self }

    var color: Color {
        switch self {
        case .infra: .chartInfra
        case .downtime: .chartDowntime
        case .total: .white.opacity(0.75)
        }
    }

    func value(of point: CostCurve.Point) -> Double {
        switch self {
        case .infra: point.infra
        case .downtime: point.downtime
        case .total: point.total
        }
    }
}
