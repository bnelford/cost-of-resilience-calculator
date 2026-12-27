import Foundation

enum CloudProvider: String, Codable, CaseIterable, Identifiable, Sendable {
    case aws, gcp, azure

    var id: Self { self }

    var label: String {
        switch self {
        case .aws: "AWS"
        case .gcp: "Google Cloud"
        case .azure: "Azure"
        }
    }
}

struct CatalogEntry: Equatable, Sendable {
    let label: String
    let availability: Double
    let aws: Double
    let gcp: Double
    let azure: Double

    func hourlyCost(on provider: CloudProvider) -> Double {
        switch provider {
        case .aws: aws
        case .gcp: gcp
        case .azure: azure
        }
    }
}

/// Illustrative retail prices. These mirror the `catalog` object in the site's `index.html`;
/// `CatalogParityTests` fails if the two drift apart.
enum SKU: String, Codable, CaseIterable, Identifiable, Sendable {
    case webBasic = "web-basic"
    case dbBasic = "db-basic"
    case dbHA = "db-ha"
    case cacheHA = "cache-ha"
    case queue
    case cdn
    case search
    case analytics

    var id: Self { self }

    var entry: CatalogEntry {
        switch self {
        case .webBasic:
            CatalogEntry(label: "Web compute node", availability: 0.995, aws: 0.06, gcp: 0.065, azure: 0.07)
        case .dbBasic:
            CatalogEntry(label: "Relational DB (single AZ)", availability: 0.999, aws: 0.35, gcp: 0.33, azure: 0.32)
        case .dbHA:
            CatalogEntry(label: "Relational DB (HA / multi-AZ)", availability: 0.9995, aws: 0.55, gcp: 0.52, azure: 0.5)
        case .cacheHA:
            CatalogEntry(label: "In-memory cache (HA)", availability: 0.999, aws: 0.25, gcp: 0.24, azure: 0.22)
        case .queue:
            CatalogEntry(label: "Managed queue", availability: 0.999, aws: 0.04, gcp: 0.038, azure: 0.036)
        case .cdn:
            CatalogEntry(label: "CDN / edge", availability: 0.998, aws: 0.02, gcp: 0.022, azure: 0.021)
        case .search:
            CatalogEntry(label: "Search cluster", availability: 0.998, aws: 0.4, gcp: 0.38, azure: 0.36)
        case .analytics:
            CatalogEntry(label: "Analytics pipeline", availability: 0.995, aws: 0.3, gcp: 0.28, azure: 0.27)
        }
    }
}

enum Preset: String, CaseIterable, Identifiable, Sendable {
    case simple, tiered, large

    var id: Self { self }

    var label: String {
        switch self {
        case .simple: "Simple web + DB"
        case .tiered: "Web + cache + DB"
        case .large: "Large distributed"
        }
    }

    var items: [(sku: SKU, replicas: Int)] {
        switch self {
        case .simple: [(.webBasic, 2), (.dbBasic, 1)]
        case .tiered: [(.cdn, 2), (.webBasic, 3), (.cacheHA, 2), (.dbHA, 1)]
        case .large:
            [(.cdn, 3), (.webBasic, 6), (.queue, 3), (.cacheHA, 3), (.dbHA, 2), (.search, 2), (.analytics, 2)]
        }
    }
}
