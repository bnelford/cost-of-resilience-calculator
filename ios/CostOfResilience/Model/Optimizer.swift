import Foundation

/// Finds the replica counts that meet the target at the lowest infrastructure plus downtime cost,
/// or the counts that come closest when nothing meets it.
///
/// The site checks all 6ⁿ combinations. This gives the same answer without enumerating them:
/// after each component, any partial mix that is both no cheaper and no more available than another
/// can never end up in the best full mix, so it is dropped.
enum Optimizer {
    static let maxReplicas = 6

    private struct Mix {
        let availability: Double
        let hourlyCost: Double
        let parent: Int
        let replicas: Int
    }

    static func bestReplicas(for scenario: Scenario) -> [Int]? {
        guard !scenario.components.isEmpty else { return nil }

        var layers: [[Mix]] = [[Mix(availability: 1, hourlyCost: 0, parent: -1, replicas: 0)]]
        for component in scenario.components {
            let options = (1...maxReplicas).map { count -> (Int, Double, Double) in
                var copy = component
                copy.replicas = count
                return (count, copy.effectiveAvailability, component.hourlyCost * Double(count))
            }
            var candidates: [Mix] = []
            candidates.reserveCapacity(layers[layers.count - 1].count * maxReplicas)
            for (parent, mix) in layers[layers.count - 1].enumerated() {
                for (count, availability, cost) in options {
                    candidates.append(Mix(
                        availability: mix.availability * availability,
                        hourlyCost: mix.hourlyCost + cost,
                        parent: parent,
                        replicas: count
                    ))
                }
            }
            layers.append(undominated(candidates))
        }

        let finalists = layers[layers.count - 1]
        let scored = finalists.map {
            Metrics(availability: $0.availability, hourlyCost: $0.hourlyCost, scenario: scenario)
        }
        guard var index = scored.indices.min(by: { isBetter(scored[$0], than: scored[$1]) }) else { return nil }

        var replicas: [Int] = []
        for layer in layers.dropFirst().reversed() {
            replicas.append(layer[index].replicas)
            index = layer[index].parent
        }
        return replicas.reversed()
    }

    static func isBetter(_ a: Metrics, than b: Metrics) -> Bool {
        if a.meetsTarget != b.meetsTarget { return a.meetsTarget }
        if !a.meetsTarget, a.gap != b.gap { return a.gap < b.gap }
        return a.periodTotal < b.periodTotal
    }

    private static func undominated(_ mixes: [Mix]) -> [Mix] {
        let sorted = mixes.sorted {
            $0.hourlyCost != $1.hourlyCost ? $0.hourlyCost < $1.hourlyCost : $0.availability > $1.availability
        }
        var kept: [Mix] = []
        var bestAvailability = -Double.infinity
        for mix in sorted where mix.availability > bestAvailability {
            kept.append(mix)
            bestAvailability = mix.availability
        }
        return kept
    }
}
