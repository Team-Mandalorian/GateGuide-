//
//  GateGuideApp.swift
//  GateGuide
//
//  Created by Danielle Goldberg on 11/25/26.
//

import SwiftUI
import SwiftData

@main
struct GateGuideApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .modelContainer(for: [ServiceDogProfile.self, TravelDocument.self])
    }
}
