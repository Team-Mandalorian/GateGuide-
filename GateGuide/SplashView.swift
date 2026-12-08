//
//  SplashView.swift
//  GateGuide
//
//  Created by Samer Kanbar on 12/8/26.
//

import SwiftUI

struct SplashView: View {
    
    @State private var isActive = false
    @State private var size = 0.8
    @State private var opacity = 0.5
    
    
    var body: some View {
        
        if isActive {
            ContentView()
        } else {
            ZStack {
                Color(UIColor.systemBackground)
                    .ignoresSafeArea()
                
                Image(.launchIcon)
                    .resizable()
                    .scaledToFit()
                
                    .frame(width: 200, height: 200)
                    .scaleEffect(size)
                    .opacity(opacity)
                
                    .onAppear {
                        withAnimation(.easeIn(duration: 1.0)) {
                            self.size = 1.0
                            self.opacity = 1.0
                        }
                    }
                
            }
            .onAppear {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                    withAnimation {
                        self.isActive = true
                    }
                }
            }
        }
        
    }
}

#Preview {
    SplashView()
}
