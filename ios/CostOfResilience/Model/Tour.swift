import Foundation
import Observation

enum TourStep: Int, CaseIterable, Sendable {
    case results, goal, servicePath, optimize

    var title: String {
        switch self {
        case .results: "What does another nine cost?"
        case .goal: "Set your goal"
        case .servicePath: "Build your service path"
        case .optimize: "Find the cheapest mix"
        }
    }

    var message: String {
        switch self {
        case .results: "These results show your uptime, expected downtime and spend. They update as you change anything."
        case .goal: "Choose a target availability and what a minute of downtime costs your business."
        case .servicePath: "Add replicas with + and watch uptime and cost climb. Tap a component to edit it."
        case .optimize: "Optimize mix picks the replica counts that meet your target for the least infrastructure plus downtime cost."
        }
    }
}

/// The first-run tour. It starts by itself until it has been finished or skipped once.
@MainActor
@Observable
final class Tour {
    static let completedKey = "tour.completed"

    private(set) var step: TourStep?
    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func startIfNeeded() {
        if !defaults.bool(forKey: Self.completedKey) { start() }
    }

    func start() {
        step = TourStep.allCases.first
    }

    func next() {
        guard let step else { return }
        if let following = TourStep(rawValue: step.rawValue + 1) {
            self.step = following
        } else {
            end()
        }
    }

    func end() {
        step = nil
        defaults.set(true, forKey: Self.completedKey)
    }

    /// Whether a part of the screen should fade back because the tour is describing another.
    func dims(_ part: TourStep?) -> Bool {
        step != nil && step != part
    }
}
