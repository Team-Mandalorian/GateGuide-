// RouteDirectionsView.swift
// The written, step-by-step directions for a planned route.

import SwiftUI

struct RouteDirectionsView: View {
    let plan: RoutePlanner.Plan

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                GateGuideScreenHeader(
                    eyebrow: "About \(Int(plan.route.totalFeet.rounded())) feet · \(plan.route.steps.count) steps",
                    title: plan.gate.title
                )

                if !plan.note.isEmpty {
                    Text(plan.note)
                        .font(.footnote)
                        .foregroundStyle(GateGuideTheme.inkSecondary)
                }

                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(plan.route.steps.enumerated()), id: \.element.id) { index, step in
                        if index > 0 {
                            Divider()
                                .overlay(GateGuideTheme.subtleBorder)
                        }
                        stepRow(number: index + 1, step: step)
                    }
                }
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(GateGuideTheme.cardSurface)
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .stroke(GateGuideTheme.subtleBorder, lineWidth: 1)
                        )
                )
            }
            .padding(.horizontal, 20)
            .padding(.top, 4)
            .padding(.bottom, 32)
        }
        .background(GateGuideTheme.canvasBackground.ignoresSafeArea())
        .navigationTitle("Directions")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            GateGuideBrandToolbar(airportCode: "DTW", showBrandLeading: false)
        }
    }

    private func stepRow(number: Int, step: RouteStep) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon(for: step.kind))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(GateGuideTheme.forestPrimary)
                .frame(width: 36, height: 36)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(GateGuideTheme.mintTint)
                )
                .accessibilityHidden(true)

            Text("\(number). \(step.text)")
                .font(.subheadline)
                .foregroundStyle(GateGuideTheme.inkPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 8)
        }
        .padding(12)
    }

    private func icon(for kind: StepKind) -> String {
        switch kind {
        case .walk:   return "figure.walk"
        case .turn:   return "arrow.turn.up.right"
        case .arrive: return "mappin.and.ellipse"
        }
    }
}
