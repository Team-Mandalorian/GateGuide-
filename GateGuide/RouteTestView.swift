// RouteTestView.swift
// A separate test screen for the routing: pick two gates, tap the button, read the steps.
// It does not touch ContentView, so nothing you have already built is replaced.
//
// It needs these in the project (target ticked):
//   DTWModels.swift, DTWRouter.swift, dtw_concourse_A.json
//
// Only the gates that connect to the walkway network in the data are listed.
// I could not compile this here (no Swift on my side), so expect to fix a small
// error or two on the first build.

import SwiftUI

struct RouteTestView: View {
    // The 29 A gates that attach to the main walkway network in dtw_concourse_A.json.
    private let routableGates = [
        "A1", "A2", "A3", "A4", "A5", "A6", "A7", "A9", "A11", "A15",
        "A17", "A21", "A23", "A25", "A31", "A33", "A45", "A47", "A57", "A59",
        "A65", "A67", "A69", "A70", "A71", "A72", "A74", "A76", "A78"
    ]

    @State private var concourse: ConcourseMap?
    @State private var router: Router?
    @State private var from = "A15"
    @State private var to = "A6"
    @State private var route: Route?
    @State private var message = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Route") {
                    Picker("From gate", selection: $from) {
                        ForEach(routableGates, id: \.self) { Text("Gate \($0)").tag($0) }
                    }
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
                        ForEach(Array(route.steps.enumerated()), id: \.offset) { index, step in
                            Text("\(index + 1). \(step.text)")
                        }
                    }
                }
            }
            .navigationTitle("DTW concourse A")
        }
        .task { load() }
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
        guard let concourse, let router else {
            message = "The data is not loaded."
            return
        }
        guard from != to else {
            message = "Pick two different gates."
            return
        }
        guard let start = concourse.points.first(where: { $0.kind == .gate && $0.name == from }),
              let end = concourse.points.first(where: { $0.kind == .gate && $0.name == to }) else {
            message = "One of the gates is not in the data."
            return
        }
        do {
            route = try router.route(from: start.id, to: end.id)
        } catch {
            message = error.localizedDescription
        }
    }
}

#Preview {
    RouteTestView()
}
