import Foundation
import JavaScriptCore
import Testing
@testable import CostOfResilience

private let us = Locale(identifier: "en_US")

private func expect(
    _ scenario: Scenario,
    availability: String, gap: String, downtime: String, downtimeCost: String, monthly: String, annual: String,
    sourceLocation: SourceLocation = #_sourceLocation
) throws {
    let metrics = try #require(scenario.metrics, sourceLocation: sourceLocation)
    #expect(Format.availability(metrics.availability, locale: us) == availability, sourceLocation: sourceLocation)
    #expect(Format.gap(metrics.gap, locale: us) == gap, sourceLocation: sourceLocation)
    #expect(Format.minutes(metrics.downtimeMinutes, locale: us) == downtime, sourceLocation: sourceLocation)
    #expect(Format.money(metrics.downtimeCost, locale: us) == downtimeCost, sourceLocation: sourceLocation)
    #expect(Format.money(metrics.monthlyCost, locale: us) == monthly, sourceLocation: sourceLocation)
    #expect(Format.money(metrics.annualCost, locale: us) == annual, sourceLocation: sourceLocation)
}

/// Expected values are the ones asserted against the site in `tests/calculator.test.js`.
struct SiteParityTests {
    @Test func defaults() throws {
        try expect(Scenario(), availability: "99.897%", gap: "0.003%", downtime: "540.8 min",
                   downtimeCost: "$811,241", monthly: "$548", annual: "$6,570")
    }

    @Test func editedGoals() throws {
        var scenario = Scenario()
        scenario.target = .fourNines
        scenario.impactPerMinute = 2500
        scenario.period = .month
        try expect(scenario, availability: "99.897%", gap: "0.093%", downtime: "44.5 min",
                   downtimeCost: "$111,129", monthly: "$548", annual: "$6,570")
    }

    @Test func presets() throws {
        var scenario = Scenario()
        scenario.apply(.simple)
        try expect(scenario, availability: "99.898%", gap: "0.002%", downtime: "538.7 min",
                   downtimeCost: "$808,090", monthly: "$343", annual: "$4,117")
        scenario.apply(.tiered)
        try expect(scenario, availability: "99.949%", gap: "0.000%", downtime: "265.5 min",
                   downtimeCost: "$398,239", monthly: "$927", annual: "$11,125")
        scenario.apply(.large)
        try expect(scenario, availability: "99.997%", gap: "0.000%", downtime: "15.4 min",
                   downtimeCost: "$23,068", monthly: "$2,767", annual: "$33,200")
    }

    @Test func providers() throws {
        var scenario = Scenario()
        scenario.setProvider(.gcp)
        try expect(scenario, availability: "99.947%", gap: "0.000%", downtime: "276.5 min",
                   downtimeCost: "$414,688", monthly: "$530", annual: "$6,360")
        scenario.setProvider(.azure)
        try expect(scenario, availability: "99.947%", gap: "0.000%", downtime: "276.5 min",
                   downtimeCost: "$414,688", monthly: "$520", annual: "$6,237")
    }

    @Test func addedComponents() throws {
        var scenario = Scenario()
        scenario.components.append(.fromCatalog(.search, provider: .aws))
        try expect(scenario, availability: "99.697%", gap: "0.203%", downtime: "1,590.9 min",
                   downtimeCost: "$2,386,418", monthly: "$840", annual: "$10,074")
    }

    @Test func catalogLookup() throws {
        var scenario = Scenario()
        scenario.components[1].applyCatalogPrice(from: .aws)
        try expect(scenario, availability: "99.947%", gap: "0.000%", downtime: "278.0 min",
                   downtimeCost: "$417,052", monthly: "$548", annual: "$6,570")
    }

    @Test func optimizedDefaults() throws {
        var scenario = Scenario()
        let replicas = try #require(Optimizer.bestReplicas(for: scenario))
        #expect(replicas == [3, 2, 3])
        for (index, count) in replicas.enumerated() { scenario.components[index].replicas = count }
        // The site rounds this to "100.000%"; the app shows the digits that keep it below 100.
        try expect(scenario, availability: "99.9999%", gap: "0.000%", downtime: "0.6 min",
                   downtimeCost: "$893", monthly: "$1,022", annual: "$12,264")
    }
}

struct CatalogParityTests {
    @Test func matchesSite() throws {
        let html = try String(
            contentsOf: URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../index.html"),
            encoding: .utf8
        )
        let context = try #require(JSContext())
        for name in ["catalog", "templates"] {
            let start = try #require(html.range(of: "const \(name) = {"))
            let end = try #require(html.range(of: "\n    };", range: start.upperBound..<html.endIndex))
            context.evaluateScript("var" + html[start.lowerBound..<end.upperBound].dropFirst("const".count))
        }
        #expect(context.exception == nil)

        let catalog = try #require(context.objectForKeyedSubscript("catalog").toDictionary() as? [String: [String: Any]])
        #expect(Set(catalog.keys) == Set(SKU.allCases.map(\.rawValue)))
        for sku in SKU.allCases {
            let site = try #require(catalog[sku.rawValue])
            let prices = try #require(site["providers"] as? [String: Double])
            #expect(site["label"] as? String == sku.entry.label)
            #expect(site["availability"] as? Double == sku.entry.availability)
            for provider in CloudProvider.allCases {
                #expect(prices[provider.rawValue] == sku.entry.hourlyCost(on: provider), "\(sku) \(provider)")
            }
        }

        let templates = try #require(context.objectForKeyedSubscript("templates").toDictionary() as? [String: [[String: Any]]])
        #expect(Set(templates.keys) == Set(Preset.allCases.map(\.rawValue)))
        for preset in Preset.allCases {
            let site = try #require(templates[preset.rawValue])
            #expect(site.compactMap { $0["sku"] as? String } == preset.items.map(\.sku.rawValue))
            #expect(site.compactMap { $0["replicas"] as? Int } == preset.items.map(\.replicas))
        }
    }
}

struct OptimizerTests {
    /// The site's approach: score every combination.
    private func exhaustive(_ scenario: Scenario) -> Metrics? {
        var best: Metrics?
        func search(_ index: Int, _ current: Scenario) {
            guard index < current.components.count else {
                if let metrics = current.metrics, best.map({ Optimizer.isBetter(metrics, than: $0) }) ?? true {
                    best = metrics
                }
                return
            }
            for count in 1...Optimizer.maxReplicas {
                var next = current
                next.components[index].replicas = count
                search(index + 1, next)
            }
        }
        search(0, scenario)
        return best
    }

    @Test func matchesExhaustiveSearch() throws {
        var generator = SystemRandomNumberGenerator()
        for _ in 0..<150 {
            var scenario = Scenario()
            scenario.target = SLO.allCases.randomElement(using: &generator)!
            scenario.period = Period.allCases.randomElement(using: &generator)!
            scenario.impactPerMinute = [0, 0.01, 1, 50, 1500].randomElement(using: &generator)!
            scenario.components = (0..<Int.random(in: 1...4, using: &generator)).map { _ in
                Component(name: "c", availability: .random(in: 0.5...0.9999, using: &generator),
                          hourlyCost: .random(in: 0...3, using: &generator), replicas: 1)
            }
            var optimized = scenario
            for (index, count) in try #require(Optimizer.bestReplicas(for: scenario)).enumerated() {
                optimized.components[index].replicas = count
            }
            #expect(optimized.metrics == exhaustive(scenario), "\(scenario)")
        }
    }

    @Test func unreachableTargetGetsClosest() throws {
        var scenario = Scenario()
        scenario.target = .fiveNines
        scenario.components[0].availability = 0.5
        #expect(try #require(Optimizer.bestReplicas(for: scenario))[0] == 6)
    }

    @Test func largeScenarioStaysFast() throws {
        var scenario = Scenario()
        scenario.components = (0..<20).map { index in
            Component(name: "c", availability: 0.99 + Double(index) * 0.00047,
                      hourlyCost: 0.0713 + Double(index * index) * 0.01317, replicas: 1)
        }
        let elapsed = try ContinuousClock().measure { _ = try #require(Optimizer.bestReplicas(for: scenario)) }
        print("20 components: \(elapsed)")
        #expect(elapsed < .seconds(5))
    }

    @Test func emptyScenario() {
        var scenario = Scenario()
        scenario.components = []
        #expect(Optimizer.bestReplicas(for: scenario) == nil)
        #expect(scenario.metrics == nil)
    }
}

struct CostCurveTests {
    @Test func bestIsTheLowestTotalOfAnyMix() throws {
        let scenario = Scenario()
        var totals: [Double] = []
        for a in 1...6 { for b in 1...6 { for c in 1...6 {
            var copy = scenario
            for (index, count) in [a, b, c].enumerated() { copy.components[index].replicas = count }
            totals.append(try #require(copy.metrics).periodTotal)
        } } }
        let curve = try #require(CostCurve(scenario: scenario))
        #expect(curve.best.total == totals.min())
        #expect(curve.points.contains(curve.best))
        #expect(curve.takeaway.hasPrefix("More redundancy still pays"))
    }

    @Test func tradesInfraForDowntime() throws {
        let points = try #require(CostCurve(scenario: Scenario())).points
        for (a, b) in zip(points, points.dropFirst()) {
            #expect(a.availability < b.availability && a.infra < b.infra && a.downtime > b.downtime)
        }
    }

    @Test func takeawayFollowsTheMix() throws {
        var scenario = Scenario()
        for (index, count) in try #require(Optimizer.bestReplicas(for: scenario)).enumerated() {
            scenario.components[index].replicas = count
        }
        #expect(try #require(CostCurve(scenario: scenario)).takeaway.hasPrefix("Your mix has the lowest total cost."))
        for index in scenario.components.indices { scenario.components[index].replicas = 6 }
        #expect(try #require(CostCurve(scenario: scenario)).takeaway.hasPrefix("You are past the point"))
    }

    @Test func freeDowntimeAndEmptyScenarios() throws {
        var scenario = Scenario()
        scenario.impactPerMinute = 0
        let curve = try #require(CostCurve(scenario: scenario))
        #expect(curve.best == curve.points.first)
        scenario.components = []
        #expect(CostCurve(scenario: scenario) == nil)
    }

    @Test func largeScenarioIsThinned() throws {
        var scenario = Scenario()
        scenario.components = (0..<20).map { index in
            Component(name: "c", availability: 0.99 + Double(index) * 0.00047,
                      hourlyCost: 0.0713 + Double(index * index) * 0.01317, replicas: 1)
        }
        let curve = try #require(CostCurve(scenario: scenario))
        #expect(curve.points.count <= 124)
        #expect(curve.points.contains(curve.best))
    }
}

struct FormatTests {
    @Test func neverRoundsUpToPerfect() {
        #expect(Format.availability(0.999, locale: us) == "99.900%")
        #expect(Format.availability(0.9999999, locale: us) == "99.99999%")
        #expect(Format.availability(1 - 1e-14, locale: us) == ">99.999999999%")
        #expect(Format.gap(0.000001, locale: us) == "<0.001%")
        #expect(Format.gap(0, locale: us) == "0.000%")
    }
}

@MainActor
struct TourTests {
    @Test func runsOnceThenOnlyOnRequest() {
        let defaults = UserDefaults(suiteName: "test-\(UUID())")!
        let tour = Tour(defaults: defaults)
        tour.startIfNeeded()
        for step in TourStep.allCases {
            #expect(tour.step == step)
            tour.next()
        }
        #expect(tour.step == nil)

        let relaunched = Tour(defaults: defaults)
        relaunched.startIfNeeded()
        #expect(relaunched.step == nil)
        relaunched.start()
        #expect(relaunched.step == .results)
    }
}

@MainActor
struct StoreTests {
    private func makeDefaults() -> UserDefaults { UserDefaults(suiteName: "test-\(UUID())")! }

    @Test func persists() {
        let defaults = makeDefaults()
        let store = ScenarioStore(defaults: defaults)
        store.scenario.impactPerMinute = 42
        store.add(.search)
        #expect(ScenarioStore(defaults: defaults).scenario == store.scenario)
    }

    @Test func optimizeThenUndo() async {
        let store = ScenarioStore(defaults: makeDefaults())
        let original = store.scenario
        await store.optimize()
        #expect(store.scenario.components.map(\.replicas) == [3, 2, 3])
        #expect(store.optimizerNote != nil)
        store.undo()
        #expect(store.scenario == original)
        #expect(!store.canUndo && store.optimizerNote == nil)
    }

    @Test func editingClearsUndo() {
        let store = ScenarioStore(defaults: makeDefaults())
        store.apply(.large)
        #expect(store.canUndo)
        store.scenario.period = .month
        #expect(!store.canUndo)
    }
}
