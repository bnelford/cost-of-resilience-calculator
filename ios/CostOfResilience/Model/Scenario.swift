import Foundation

struct Component: Identifiable, Codable, Hashable, Sendable {
    static let availabilityRange = 0.5...0.9999999
    static let replicaRange = 1...99

    var id = UUID()
    var name: String
    /// Availability of one instance, as a fraction.
    var availability: Double
    var hourlyCost: Double
    var replicas: Int
    var sku: SKU?

    /// The component is down only when every replica is down.
    var effectiveAvailability: Double {
        let single = min(max(availability, Self.availabilityRange.lowerBound), Self.availabilityRange.upperBound)
        return 1 - pow(1 - single, Double(max(1, replicas)))
    }

    var monthlyCost: Double {
        hourlyCost * Double(max(1, replicas)) * Scenario.hoursPerMonth
    }

    mutating func applyCatalogPrice(from provider: CloudProvider) {
        guard let entry = sku?.entry else { return }
        hourlyCost = entry.hourlyCost(on: provider)
        availability = entry.availability
    }

    static func fromCatalog(_ sku: SKU, provider: CloudProvider, replicas: Int = 1) -> Component {
        Component(
            name: sku.entry.label,
            availability: sku.entry.availability,
            hourlyCost: sku.entry.hourlyCost(on: provider),
            replicas: replicas,
            sku: sku
        )
    }
}

enum SLO: Double, Codable, CaseIterable, Identifiable, Sendable {
    case twoNines = 0.99
    case twoNinesFive = 0.995
    case threeNines = 0.999
    case threeNinesFive = 0.9995
    case fourNines = 0.9999
    case fiveNines = 0.99999

    var id: Self { self }

    var label: String {
        switch self {
        case .twoNines: "99.0%"
        case .twoNinesFive: "99.5%"
        case .threeNines: "99.9%"
        case .threeNinesFive: "99.95%"
        case .fourNines: "99.99%"
        case .fiveNines: "99.999%"
        }
    }
}

enum Period: String, Codable, CaseIterable, Identifiable, Sendable {
    case year, quarter, month

    var id: Self { self }

    var label: String { rawValue.capitalized }

    var minutes: Double {
        switch self {
        case .year: 365 * 24 * 60
        case .quarter: 90 * 24 * 60
        case .month: 30 * 24 * 60
        }
    }
}

struct Scenario: Codable, Equatable, Sendable {
    static let hoursPerMonth = 730.0

    var target: SLO = .threeNines
    var impactPerMinute: Double = 1500
    var period: Period = .year
    /// Change with `setProvider` so catalog components are repriced.
    private(set) var provider: CloudProvider = .aws
    var components: [Component] = [
        Component(name: "API Gateway", availability: 0.995, hourlyCost: 0.06, replicas: 2, sku: .webBasic),
        Component(name: "Primary Database", availability: 0.999, hourlyCost: 0.55, replicas: 1, sku: .dbHA),
        Component(name: "Async Queue", availability: 0.998, hourlyCost: 0.04, replicas: 2, sku: .queue),
    ]

    mutating func setProvider(_ newProvider: CloudProvider) {
        provider = newProvider
        for index in components.indices {
            components[index].applyCatalogPrice(from: newProvider)
        }
    }

    mutating func apply(_ preset: Preset) {
        components = preset.items.map { .fromCatalog($0.sku, provider: provider, replicas: $0.replicas) }
    }

    /// `nil` when there is no service path to evaluate.
    var metrics: Metrics? {
        guard !components.isEmpty else { return nil }
        return Metrics(
            availability: components.reduce(1) { $0 * $1.effectiveAvailability },
            hourlyCost: components.reduce(0) { $0 + $1.hourlyCost * Double(max(1, $1.replicas)) },
            scenario: self
        )
    }
}

struct Metrics: Equatable, Sendable {
    let availability: Double
    let gap: Double
    let downtimeMinutes: Double
    let downtimeCost: Double
    let monthlyCost: Double
    /// Infrastructure spend over the same period as `downtimeCost`, so the two can be added.
    let periodInfraCost: Double

    var annualCost: Double { monthlyCost * 12 }
    var meetsTarget: Bool { gap == 0 }
    var periodTotal: Double { periodInfraCost + downtimeCost }

    init(availability: Double, hourlyCost: Double, scenario: Scenario) {
        self.availability = availability
        gap = max(scenario.target.rawValue - availability, 0)
        downtimeMinutes = (1 - availability) * scenario.period.minutes
        downtimeCost = downtimeMinutes * scenario.impactPerMinute
        monthlyCost = hourlyCost * Scenario.hoursPerMonth
        periodInfraCost = hourlyCost * (scenario.period.minutes / 60)
    }
}
