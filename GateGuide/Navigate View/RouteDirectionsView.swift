// RouteDirectionsView.swift
// The written, step-by-step directions for a planned route.

import SwiftUI

struct RouteDirectionsView: View {
    let plan: RoutePlanner.Plan

    var body: some View {
        List {
            if !plan.note.isEmpty {
                Section {
                    Text(plan.note)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            Section("About \(Int(plan.route.totalFeet.rounded())) feet, \(plan.route.steps.count) steps") {
                ForEach(Array(plan.route.steps.enumerated()), id: \.element.id) { index, step in
                    Label {
                        Text("\(index + 1). \(step.text)")
                    } icon: {
                        Image(systemName: icon(for: step.kind))
                            .accessibilityHidden(true)
                    }
                }
            }
        }
        .navigationTitle("Directions to \(plan.gate.title)")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func icon(for kind: StepKind) -> String {
        switch kind {
        case .walk:   return "figure.walk"
        case .turn:   return "arrow.turn.up.right"
        case .arrive: return "mappin.and.ellipse"
        }
    }
}
