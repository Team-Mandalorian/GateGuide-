//
//  GateGuideTheme.swift
//  GateGuide
//
//  Created by Samer Kanbar on 12/3/26.

import SwiftUI

enum GateGuideTheme {
    static let canvasBackground = Color(red: 0.965, green: 0.976, blue: 0.973) // #F6F9F8
    static let cardSurface      = Color.white                                   // #FFFFFF
    static let mintTint         = Color(red: 0.863, green: 0.925, blue: 0.894) // #DCECE4
    static let forestPrimary    = Color(red: 0.059, green: 0.298, blue: 0.227) // #0F4C3A
    static let inkPrimary       = Color(red: 0.055, green: 0.122, blue: 0.102) // #0E1F1A
    static let inkSecondary     = Color(red: 0.341, green: 0.435, blue: 0.404) // #576F67
    static let subtleBorder     = Color(red: 0.886, green: 0.918, blue: 0.902) // #E2EAE6
}

/// Native Liquid Glass toolbar items (`GateGuide` brand badge + `DTW` airport code).
struct GateGuideBrandToolbar: ToolbarContent {
    var airportCode: String = "DTW"
    var showBrandLeading: Bool = true

    var body: some ToolbarContent {
        if showBrandLeading {
            ToolbarItem(placement: .topBarLeading) {
                HStack(spacing: 8) {
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(GateGuideTheme.forestPrimary)
                        .frame(width: 26, height: 26)
                        .overlay {
                            Image(systemName: "arrow.up.right")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(.white)
                        }

                    Text("GateGuide")
                        .font(.headline.weight(.bold))
                        .foregroundStyle(GateGuideTheme.inkPrimary)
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
                .font(.caption.weight(.semibold))
                .tracking(0.8)
                .foregroundStyle(GateGuideTheme.inkSecondary)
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
                .font(.caption2.weight(.semibold))
                .tracking(0.9)
                .foregroundStyle(GateGuideTheme.inkSecondary)

            Text(title)
                .font(.largeTitle.weight(.bold))
                .foregroundStyle(GateGuideTheme.inkPrimary)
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
                Text(title)
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Image(systemName: systemImage)
                    .font(.subheadline.weight(.semibold))
            }
            .foregroundStyle(style == .primary ? .white : GateGuideTheme.forestPrimary)
            .padding(.horizontal, 18)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(style == .primary ? GateGuideTheme.forestPrimary : GateGuideTheme.mintTint)
            )
        }
        .buttonStyle(.plain)
    }
}
