// RouteTestView.swift
// A separate test screen for the routing: directions start from your current location
// (or a default walkway point when there is none); pick a destination gate, tap the
// button, read the steps.
// It does not touch ContentView, so nothing you have already built is replaced.
//
// It needs these in the project (target ticked):
//   DTWModels.swift, DTWRouter.swift, LocationProvider.swift, dtw_concourse_A.json
//
// Only the gates that connect to the walkway network in the data are listed.

import SwiftUI

struct RouteTestView: View {
    // The 29 A gates that attach to the main walkway network in dtw_concourse_A.json.
    private let routableGates = [
        "A1", "A2", "A3", "A4", "A5", "A6", "A7", "A9", "A11", "A15",
        "A17", "A21", "A23", "A25", "A31", "A33", "A45", "A47", "A57", "A59",
        "A65", "A67", "A69", "A70", "A71", "A72", "A74", "A76", "A78"
    ]

    // Used when Location Services has no location, or the location is not
    // near a walkway in concourse A (for example when testing away from DTW).
    private let defaultStart = Coordinate(latitude: 42.2083379, longitude: -83.3583425)

    @State private var location = LocationProvider()
    @State private var compass = HeadingProvider()
    @State private var concourse: ConcourseMap?
    @State private var router: Router?
    @State private var to = "A6"
    @State private var route: Route?
    @State private var message = ""
    @State private var note = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Route") {
                    LabeledContent("From") {
                        VStack(alignment: .trailing) {
                            Text(location.coordinate == nil ? "Default start" : "Your location")
                            Text(coordinateText(location.coordinate ?? defaultStart))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    if !location.status.isEmpty {
                        Text(location.status)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    Text(compass.status)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Picker("To gate", selection: $to) {
                        ForEach(routableGates, id: \.self) { Text("Gate \($0)").tag($0) }
                    }
                    Button("Get directions") { findRoute() }
                }

                if !message.isEmpty {
                    Section("Problem") { Text(message) }
                }

                if let route {
                    Section("About \(Int(route.totalFeet.rounded())) feet, \(route.steps.count) steps") {
                        if !note.isEmpty {
                            Text(note)
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                        ForEach(Array(route.steps.enumerated()), id: \.offset) { index, step in
                            Text("\(index + 1). \(step.text)")
                        }
                    }
                }
            }
            .navigationTitle("DTW concourse A")
        }
        .task { load() }
        .task { await location.start() }
        .onAppear { compass.start() }
        .onDisappear { compass.stop() }
    }

    private func coordinateText(_ c: Coordinate) -> String {
        String(format: "%.7f, %.7f", c.latitude, c.longitude)
    }

    private func startPoint(at coordinate: Coordinate) -> IndoorPoint {
        IndoorPoint(id: "start/current", kind: .other, name: "Your location",
                    coordinate: coordinate)
    }

    private func load() {
        guard let url = Bundle.main.url(forResource: "dtw_concourse_A", withExtension: "json") else {
            message = "dtw_concourse_A.json is not in the app. Check that its target is ticked."
            return
        }
        do {
            let data = try Data(contentsOf: url)
            let loaded = try JSONDecoder().decode(ConcourseMap.self, from: data)
            concourse = loaded
            router = Router(map: loaded)
        } catch {
            message = "Could not load the data: \(error)"
        }
    }

    private func findRoute() {
        route = nil
        message = ""
        note = ""
        guard let concourse, let router else {
            message = "The data is not loaded."
            return
        }
        guard let end = concourse.points.first(where: { $0.kind == .gate && $0.name == to }) else {
            message = "Gate \(to) is not in the data."
            return
        }
        // Only a trustworthy compass reading is passed on; without one the first
        // step names a gate to walk toward instead of saying left or right.
        let heading = compass.reliableHeading
        do {
            if let current = location.coordinate {
                do {
                    route = try router.route(from: startPoint(at: current), to: end.id,
                                             heading: heading)
                } catch RoutingError.notOnWalkway(_, let feet) {
                    // Too far from concourse A to route; use the default start instead.
                    // The compass says nothing about which way someone faces at a place
                    // they are not, so it is not used here.
                    route = try router.route(from: startPoint(at: defaultStart), to: end.id)
                    note = "You are \(Int(feet)) feet from the nearest walkway, so the default start was used."
                }
            } else {
                route = try router.route(from: startPoint(at: defaultStart), to: end.id)
            }
        } catch {
            message = error.localizedDescription
        }
    }
}

#Preview {
    RouteTestView()
}
