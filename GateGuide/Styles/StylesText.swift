//
//  StylesText.swift
//  GateGuide
//
//  Created by Kevin on 12/8/26.
//

import SwiftUI

/// GateGuide type scale, set in Helvetica Neue (ships with iOS, no bundling needed).
///
/// Sizes follow the HIG defaults at the standard Dynamic Type size, and each role
/// scales relative to its matching system text style.
enum GateGuideTextStyle {
    case screenTitle    // Bold 34 · Large Title
    case sectionTitle   // Bold 22 · Title 2
    case cardTitle      // Bold 17 · Headline (actions and card titles)
    case body           // Regular 17 · Body
    case bodyEmphasis   // Medium 17 · Body (links, inline emphasis)
    case supporting     // Regular 13 · Footnote (supporting details)
    case caption        // Regular 12 · Caption (map labels, badges)
    case statement      // Medium 22 · Title 2 (text shown to staff, read at arm's length)

    private enum Weight {
        case regular, medium, bold

        var fontName: String {
            switch self {
            case .regular: "HelveticaNeue"
            case .medium:  "HelveticaNeue-Medium"
            case .bold:    "HelveticaNeue-Bold"
            }
        }

        /// One step heavier, used when the user turns on Bold Text.
        /// Custom fonts don't respond to that setting automatically.
        var bolder: Weight {
            switch self {
            case .regular: .medium
            case .medium, .bold: .bold
            }
        }
    }

    private var weight: Weight {
        switch self {
        case .screenTitle, .sectionTitle, .cardTitle: .bold
        case .bodyEmphasis, .statement: .medium
        case .body, .supporting, .caption: .regular
        }
    }

    private var size: CGFloat {
        switch self {
        case .screenTitle: 34
        case .sectionTitle, .statement: 22
        case .cardTitle, .body, .bodyEmphasis: 17
        case .supporting: 13
        case .caption: 12
        }
    }

    private var relativeTo: Font.TextStyle {
        switch self {
        case .screenTitle: .largeTitle
        case .sectionTitle, .statement: .title2
        case .cardTitle: .headline
        case .body, .bodyEmphasis: .body
        case .supporting: .footnote
        case .caption: .caption
        }
    }

    /// Titles are exposed to VoiceOver as headers so they show up in the Headings rotor.
    var isHeader: Bool {
        switch self {
        case .screenTitle, .sectionTitle, .cardTitle: true
        case .body, .bodyEmphasis, .supporting, .caption, .statement: false
        }
    }

    func font(legibilityWeight: LegibilityWeight? = nil) -> Font {
        let resolvedWeight = legibilityWeight == .bold ? weight.bolder : weight
        return .custom(resolvedWeight.fontName, size: size, relativeTo: relativeTo)
    }

    /// UIKit version of the role, for places SwiftUI fonts don't reach (e.g. navigation bar titles).
    /// Scales with Dynamic Type through `UIFontMetrics`.
    var uiFont: UIFont {
        let base = UIFont(name: weight.fontName, size: size) ?? .systemFont(ofSize: size)
        return UIFontMetrics(forTextStyle: uiTextStyle).scaledFont(for: base)
    }

    private var uiTextStyle: UIFont.TextStyle {
        switch self {
        case .screenTitle: .largeTitle
        case .sectionTitle, .statement: .title2
        case .cardTitle: .headline
        case .body, .bodyEmphasis: .body
        case .supporting: .footnote
        case .caption: .caption1
        }
    }
}

extension Font {
    /// GateGuide font for a role. Use this where a `Text` must stay a `Text`
    /// (e.g. concatenation); otherwise prefer `.textStyle(_:)`.
    static func gateGuide(_ style: GateGuideTextStyle) -> Font {
        style.font()
    }
}

private struct GateGuideTextStyleModifier: ViewModifier {
    let style: GateGuideTextStyle
    @Environment(\.legibilityWeight) private var legibilityWeight

    func body(content: Content) -> some View {
        content
            .font(style.font(legibilityWeight: legibilityWeight))
            .accessibilityAddTraits(style.isHeader ? .isHeader : [])
    }
}

extension View {
    /// Applies a GateGuide text role. Works on any view (Text, Label, Button, TextField).
    /// Color is left to the call site so the same role works on light and dark surfaces.
    func textStyle(_ style: GateGuideTextStyle) -> some View {
        modifier(GateGuideTextStyleModifier(style: style))
    }
}

#Preview {
    VStack(alignment: .leading, spacing: 12) {
        Text("Screen title").textStyle(.screenTitle)
        Text("Section title").textStyle(.sectionTitle)
        Text("Card title").textStyle(.cardTitle)
        Text("Find your gate or an accessible amenity.").textStyle(.body)
        Text("Follow signs toward A24.").textStyle(.bodyEmphasis)
        Text("Uses elevators where needed").textStyle(.supporting)
        Text("CONCOURSE A").textStyle(.caption)
        Text("This is my service dog, Biscuit.").textStyle(.statement)
    }
    .foregroundStyle(Color.inkPrimary)
    .padding()
}
