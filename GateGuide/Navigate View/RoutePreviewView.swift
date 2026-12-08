// RoutePreviewView.swift
// Shows the route to a gate on the map, with its length and first step, before
// the written directions.

import SwiftUI
import MapKit

struct RoutePreviewView: View {
    let planner: RoutePlanner
    let gate: IndoorPoint

    @State private var plan: RoutePlanner.Plan?
    @State private var errorMessage = ""
    @State private var position: MapCameraPosition = .automatic
    @State private var showDirections = false

    /// An easy walking pace, in feet per minute (about 2.8 mph).
    private let feetPerMinute = 250.0

    var body: some View {
        Map(position: $position) {
            if let plan {
                MapPolyline(coordinates: plan.route.path.map(\.clCoordinate))
                    .stroke(GateGuideTheme.forestPrimary,
                            style: StrokeStyle(lineWidth: 6, lineCap: .round, lineJoin: .round))
                Marker(plan.usesDefaultStart ? "Start" : "You", systemImage: "figure.walk",
                       coordinate: plan.start.clCoordinate)
                    .tint(GateGuideTheme.inkSecondary)
            }
            Marker(gate.title, monogram: Text(gate.name),
                   coordinate: gate.coordinate.clCoordinate)
                .tint(GateGuideTheme.forestPrimary)
            UserAnnotation()
        }
        .mapStyle(.standard(pointsOfInterest: .excludingAll))
        .mapControls {
            MapCompass()
            MapScaleView()
        }
        .safeAreaInset(edge: .bottom) { summaryPanel }
        .navigationTitle("Route to \(gate.title)")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            // Plans again from the latest location and compass reading.
            Button("Update route", systemImage: "arrow.clockwise") { makePlan() }
                .tint(GateGuideTheme.forestPrimary)
        }
        .navigationDestination(isPresented: $showDirections) {
            if let plan {
                RouteDirectionsView(plan: plan)
            }
        }
        .onAppear {
            if plan == nil { makePlan() }
        }
    }

    @ViewBuilder
    private var summaryPanel: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let plan {
                let feet = Int(plan.route.totalFeet.rounded())
                let minutes = max(1, Int((plan.route.totalFeet / feetPerMinute).rounded(.up)))
                Text("About \(feet) feet · \(minutes) min walk")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(GateGuideTheme.inkPrimary)
                if let first = plan.route.steps.first {
                    Text("First: \(first.text)")
                        .font(.subheadline)
                        .foregroundStyle(GateGuideTheme.inkPrimary)
                }
                if !plan.note.isEmpty {
                    Text(plan.note)
                        .font(.footnote)
                        .foregroundStyle(GateGuideTheme.inkSecondary)
                }
                GateGuideActionButton(
                    title: "Show written directions",
                    style: .primary,
                    systemImage: "list.bullet"
                ) {
                    showDirections = true
                }
                .padding(.top, 4)
            } else if !errorMessage.isEmpty {
                Text(errorMessage)
                    .font(.subheadline)
                    .foregroundStyle(GateGuideTheme.inkPrimary)
            } else {
                ProgressView("Planning route…")
                    .tint(GateGuideTheme.forestPrimary)
                    .foregroundStyle(GateGuideTheme.inkSecondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(GateGuideTheme.cardSurface)
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(GateGuideTheme.subtleBorder, lineWidth: 1)
                )
                // Lifts the card off the map so it stays readable over busy tiles.
                .shadow(color: GateGuideTheme.inkPrimary.opacity(0.08), radius: 12, y: 4)
        )
        .padding(.horizontal, 20)
        .padding(.bottom, 8)
    }

    private func makePlan() {
        errorMessage = ""
        do {
            let newPlan = try planner.plan(to: gate)
            plan = newPlan
            position = .fitting(newPlan.route.path + [newPlan.start, gate.coordinate])
        } catch {
            plan = nil
            errorMessage = error.localizedDescription
        }
    }
}

#Preview {
    let planner = RoutePlanner()
    planner.load()
    return NavigationStack {
        if let gate = planner.gates.first(where: { $0.name == "A6" }) {
            RoutePreviewView(planner: planner, gate: gate)
        } else {
            Text(planner.loadError ?? "Gate A6 is not in the data.")
        }
    }
}
