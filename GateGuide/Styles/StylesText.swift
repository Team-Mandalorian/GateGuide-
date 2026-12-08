//
//  StylesText.swift
//  GateGuide
//
//  Created by Kevin on 12/8/26.
//

import SwiftUI

// View modifer versus property
extension Text {
    func h1() -> Text {
        self
            .font(.custom("SourceSans3-Bold", size: 34, relativeTo: .largeTitle))
            .foregroundStyle(GateGuideTheme.inkPrimary)
            .accessibilityHeading(.h1)
    }
    func h2() -> Text {
        self
            .font(.custom("SourceSans3-SemiBold", size: 22, relativeTo: .title2))
            .foregroundStyle(GateGuideTheme.inkPrimary)
            .accessibilityHeading(.h2)
    }
    func h3() -> Text {
        self
            .font(.custom("SourceSans3-SemiBold", size: 17, relativeTo: .title3))
            .foregroundStyle(GateGuideTheme.inkPrimary)
            .accessibilityHeading(.h3)
    }
    func textBody() -> some View {
        self
            .font(Font.custom("SourceSans3-Medium", size: 17, relativeTo: .body))
            .foregroundStyle(GateGuideTheme.inkPrimary)
            .lineHeight(.multiple(factor: 1.1))
    }
    func textBodyLink() -> Text {
        self
            .font(Font.custom("SourceSans3-SemiBold", size: 17, relativeTo: .body))
            .foregroundStyle(GateGuideTheme.inkPrimary)
            .accessibilityHeading(.h2)
    }
}
