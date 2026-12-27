import Foundation
import Observation

@MainActor
@Observable
final class ScenarioStore {
    private static let storageKey = "scenario.v1"

    var scenario: Scenario {
        didSet {
            guard scenario != oldValue else { return }
            // A note or undo from an earlier state would be wrong after any further edit.
            undoScenario = nil
            optimizerNote = nil
            save()
        }
    }

    private(set) var optimizerNote: String?
    private(set) var isOptimizing = false
    private var undoScenario: Scenario?
    @ObservationIgnored private let defaults: UserDefaults

    var canUndo: Bool { undoScenario != nil }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        scenario = defaults.data(forKey: Self.storageKey)
            .flatMap { try? JSONDecoder().decode(Scenario.self, from: $0) } ?? Scenario()
    }

    subscript(id: Component.ID) -> Component? {
        get { scenario.components.first { $0.id == id } }
        set {
            guard let newValue, let index = scenario.components.firstIndex(where: { $0.id == id }) else { return }
            scenario.components[index] = newValue
        }
    }

    func add(_ sku: SKU) {
        scenario.components.append(.fromCatalog(sku, provider: scenario.provider))
    }

    @discardableResult
    func addCustom() -> Component.ID {
        let component = Component(name: "New component", availability: 0.995, hourlyCost: 0.1, replicas: 1)
        scenario.components.append(component)
        return component.id
    }

    func apply(_ preset: Preset) {
        replaceScenario { $0.apply(preset) }
    }

    func undo() {
        guard let previous = undoScenario else { return }
        scenario = previous
    }

    func optimize() async {
        guard !isOptimizing, !scenario.components.isEmpty else { return }
        isOptimizing = true
        defer { isOptimizing = false }

        let input = scenario
        let replicas = await Task.detached(priority: .userInitiated) {
            Optimizer.bestReplicas(for: input)
        }.value
        // Edited while searching: the answer is for a scenario that no longer exists.
        guard let replicas, scenario == input else { return }

        replaceScenario { scenario in
            for (index, count) in replicas.enumerated() {
                scenario.components[index].replicas = count
            }
        }
        optimizerNote = note(for: scenario)
    }

    private func replaceScenario(_ change: (inout Scenario) -> Void) {
        let previous = scenario
        var next = scenario
        change(&next)
        guard next != previous else { return }
        scenario = next
        undoScenario = previous
    }

    private func note(for scenario: Scenario) -> String? {
        guard let metrics = scenario.metrics else { return nil }
        if metrics.meetsTarget {
            return "Cheapest mix that meets \(scenario.target.label): \(Format.money(metrics.periodInfraCost)) infra + \(Format.money(metrics.downtimeCost)) downtime per \(scenario.period.rawValue)."
        }
        return "No mix of 1–\(Optimizer.maxReplicas) replicas meets \(scenario.target.label). This is the closest."
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(scenario) else { return }
        defaults.set(data, forKey: Self.storageKey)
    }
}
