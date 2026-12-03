// RoutePlanner.swift
// Shared routing setup for the map screens: loads concourse A, follows the person's
// location and compass, and plans a route to a gate.
//
// The start is the person's location when it is near a walkway in concourse A;
// otherwise the default walkway point is used (for example when testing away from DTW).

import Foundation
import Observation

@Observable
final class RoutePlanner {
    /// The A gates that attach to the main walkway network in dtw_concourse_A.json.
    static let routableGateNames: Set<String> = [
        "A1", "A2", "A3", "A4", "A5", "A6", "A7", "A9", "A11", "A15",
        "A17", "A21", "A23", "A25", "A31", "A33", "A45", "A47", "A57", "A59",
        "A65", "A67", "A69", "A70", "A71", "A72", "A74", "A76", "A78"
    ]

    /// Used when there is no location, or it is not near a walkway in concourse A.
    let defaultStart = Coordinate(latitude: 42.2083379, longitude: -83.3583425)

    let location = LocationProvider()
    let compass = HeadingProvider()

    /// Routable gates, in gate-number order.
    private(set) var gates: [IndoorPoint] = []
    private(set) var loadError: String?

    @ObservationIgnored private var router: Router?

    /// A planned route and where it starts.
    struct Plan {
        let route: Route
        let gate: IndoorPoint
        let start: Coordinate
        let usesDefaultStart: Bool
        /// Why the default start was used, if it was; empty otherwise.
        let note: String
    }

    func load() {
        guard router == nil else { return }
        guard let url = Bundle.main.url(forResource: "dtw_concourse_A", withExtension: "json") else {
            loadError = "dtw_concourse_A.json is not in the app. Check that its target is ticked."
            return
        }
        do {
            let map = try JSONDecoder().decode(ConcourseMap.self, from: Data(contentsOf: url))
            router = Router(map: map)
            gates = map.points
                .filter { $0.kind == .gate && Self.routableGateNames.contains($0.name) }
                .sorted { gateNumber($0) < gateNumber($1) }
        } catch {
            loadError = "Could not load the data: \(error.localizedDescription)"
        }
    }

    func plan(to gate: IndoorPoint) throws -> Plan {
        guard let router else { throw PlannerError.notLoaded }

        if let current = location.coordinate {
            do {
                // Only a trustworthy compass reading is passed on; without one the first
                // step names a gate to walk toward instead of saying left or right.
                let route = try router.route(from: startPoint(at: current), to: gate.id,
                                             heading: compass.reliableHeading)
                return Plan(route: route, gate: gate, start: current,
                            usesDefaultStart: false, note: "")
            } catch RoutingError.notOnWalkway(_, let feet) {
                // Too far from concourse A; the compass says nothing about which way
                // someone would face at the default start, so it is not used there.
                let route = try router.route(from: startPoint(at: defaultStart), to: gate.id)
                return Plan(route: route, gate: gate, start: defaultStart, usesDefaultStart: true,
                            note: "You are \(Int(feet)) feet from the nearest walkway, so the default start was used.")
            }
        }
        let route = try router.route(from: startPoint(at: defaultStart), to: gate.id)
        return Plan(route: route, gate: gate, start: defaultStart, usesDefaultStart: true,
                    note: "Your location is not available, so the default start was used.")
    }

    private func startPoint(at coordinate: Coordinate) -> IndoorPoint {
        IndoorPoint(id: "start/current", kind: .other, name: "Your location", coordinate: coordinate)
    }

    /// "A12" -> 12, so gates sort A1, A2, ... A10 rather than A1, A10, A2.
    private func gateNumber(_ gate: IndoorPoint) -> Int {
        Int(gate.name.filter(\.isNumber)) ?? 0
    }
}

enum PlannerError: Error, LocalizedError {
    case notLoaded

    var errorDescription: String? {
        switch self {
        case .notLoaded: return "The concourse data is not loaded."
        }
    }
}
