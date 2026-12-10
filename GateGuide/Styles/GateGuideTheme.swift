//
//  GateGuideTheme.swift
//  GateGuide
//
//  Created by Samer Kanbar on 12/3/26.

import SwiftUI

/// Native Liquid Glass toolbar items (`GateGuide` brand badge + `DTW` airport code).
struct GateGuideBrandToolbar: ToolbarContent {
    var airportCode: String = "DTW"
    var showBrandLeading: Bool = true

    var body: some ToolbarContent {
        if showBrandLeading {
            ToolbarItem(placement: .topBarLeading) {
                HStack(spacing: 8) {
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(Color.forestPrimary)
                        .frame(width: 26, height: 26)
                        .overlay {
                            Image(systemName: "arrow.up.right")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(.white)
                        }

                    Text("GateGuide")
                        .font(.gateGuide(.cardTitle))
                        .foregroundStyle(Color.inkPrimary)
                        .lineLimit(1)
                }
                .fixedSize(horizontal: true, vertical: false)
                .accessibilityElement(children: .combine)
                .accessibilityLabel("GateGuide")
            }
            .sharedBackgroundVisibility(.hidden)
        }

        ToolbarItem(placement: .topBarTrailing) {
            Text(airportCode)
                .textStyle(.caption)
                .tracking(0.8)
                .foregroundStyle(Color.inkSecondary)
                .padding(.horizontal, 6)
                .fixedSize(horizontal: true, vertical: false)
                .accessibilityLabel("\(airportCode) Airport")
        }
    }
}

struct GateGuideScreenHeader: View {
    let eyebrow: String
    let title: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(eyebrow.uppercased())
                .textStyle(.caption)
                .tracking(0.9)
                .foregroundStyle(Color.inkSecondary)

            Text(title)
                .textStyle(.screenTitle)
                .foregroundStyle(Color.inkPrimary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct GateGuideActionButton: View {
    enum Style {
        case primary
        case secondary
    }

    let title: String
    let style: Style
    var systemImage: String = "arrow.right"
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack {
                // Uses the font only, so the button isn't announced as a heading.
                Text(title)
                    .font(.gateGuide(.cardTitle))
                Spacer()
                Image(systemName: systemImage)
                    .font(.subheadline.weight(.semibold))
            }
            .foregroundStyle(style == .primary ? .white : Color.forestPrimary)
            .padding(.horizontal, 18)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(style == .primary ? Color.forestPrimary : Color.mintTint)
            )
        }
        .buttonStyle(.plain)
    }
}
