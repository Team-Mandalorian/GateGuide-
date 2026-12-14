//
//  SplashView.swift
//  GateGuide
//
//  Created by Samer Kanbar on 12/8/26.
//

import SwiftUI

/// Must match the LaunchIcon size in LaunchScreen.storyboard so the hand-off has no jump.
private let launchIconSize: CGFloat = 120

struct SplashView: View {

    @State private var isActive = false
    // Start at the storyboard's exact state: full size, fully visible.
    @State private var size = 1.0
    @State private var opacity = 1.0


    var body: some View {

        if isActive {
            ContentView()
        } else {
            ZStack {
                // Same background as LaunchScreen.storyboard and the app's screens.
                Color.canvasBackground

                Image(.launchIcon)
                    .resizable()
                    .scaledToFit()

                    .frame(width: launchIconSize, height: launchIconSize)
                    .scaleEffect(size)
                    .opacity(opacity)
                    .accessibilityLabel("GateGuide")

            }
            // Center on the full screen, like the storyboard, not the safe area —
            // otherwise the icon shifts down at the hand-off.
            .ignoresSafeArea()
            .task {
                // Hold the launch frame briefly, then grow and fade into the app.
                try? await Task.sleep(for: .seconds(0.8))
                // A smooth start keeps the larger growth from reading as a jump.
                withAnimation(.easeInOut(duration: 0.7)) {
                    size = 1.6
                }
                // Fade starts partway through so the growth stays visible.
                withAnimation(.easeIn(duration: 0.4).delay(0.3)) {
                    opacity = 0
                }
                try? await Task.sleep(for: .seconds(0.7))
                withAnimation {
                    isActive = true
                }
            }
        }

    }
}

#Preview {
    SplashView()
}
