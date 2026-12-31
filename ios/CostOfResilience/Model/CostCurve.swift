import Foundation

/// Infrastructure, downtime and total cost over the period for each achievable availability.
struct CostCurve: Equatable, Sendable {
    struct Point: Identifiable, Equatable, Sendable {
        let availability: Double
        let infra: Double
        let downtime: Double

        var id: Double { availability }
        var total: Double { infra + downtime }
        /// 99.9% is 3, 99.99% is 4. Spaces the nines evenly along the axis.
        var nines: Double { -log10(1 - availability) }

        init(_ metrics: Metrics) {
            availability = metrics.availability
            infra = metrics.periodInfraCost
            downtime = metrics.downtimeCost
        }
    }

    private static let maxPoints = 120

    let points: [Point]
    let current: Point
    /// The lowest total cost, whether or not it meets the target.
    let best: Point
    /// `best` is as available as the search can go, so more nines might still pay off beyond it.
    let bestIsMostAvailable: Bool

    init?(scenario: Scenario) {
        // Costs are drawn on a log axis, which has no place for zero.
        let frontier = Optimizer.frontier(for: scenario).map(Point.init).filter { $0.availability < 1 && $0.total > 0 }
        guard let metrics = scenario.metrics, metrics.availability < 1,
              let best = frontier.min(by: { $0.total < $1.total }), let last = frontier.last
        else { return nil }
        current = Point(metrics)
        self.best = best
        bestIsMostAvailable = best == last

        // Stop a little past the interesting part. The far tail only squashes it.
        let target = -log10(1 - scenario.target.rawValue)
        let limit = max(best.nines, current.nines, target) + 1
        points = Self.thinned(frontier.filter { $0.nines <= limit }, keeping: best)
    }

    var takeaway: String {
        if current.total <= best.total * 1.001 {
            return bestIsMostAvailable
                ? "Your mix has the lowest total cost within \(Optimizer.maxReplicas) replicas each."
                : "Your mix has the lowest total cost. More nines would cost more than the downtime they prevent."
        }
        let saving = Format.money(current.total - best.total)
        return current.availability < best.availability
            ? "More redundancy still pays: \(Format.availability(best.availability)) would lower your total cost by \(saving)."
            : "You are past the point where extra nines pay: \(Format.availability(best.availability)) would lower your total cost by \(saving)."
    }

    func nearest(toNines nines: Double) -> Point? {
        points.min { abs($0.nines - nines) < abs($1.nines - nines) }
    }

    /// Keeps the cheapest point in each slice so large scenarios stay quick to draw.
    private static func thinned(_ points: [Point], keeping best: Point) -> [Point] {
        guard points.count > maxPoints, let first = points.first, let last = points.last else { return points }
        let width = (last.nines - first.nines) / Double(maxPoints)
        let slices = Dictionary(grouping: points) { Int(($0.nines - first.nines) / width) }
        let kept = slices.values.compactMap { slice in slice.min { $0.total < $1.total } }
        return Array(Set((kept + [first, last, best]).map(\.availability)))
            .sorted()
            .compactMap { availability in points.first { $0.availability == availability } }
    }
}
