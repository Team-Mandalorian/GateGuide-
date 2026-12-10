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
    let sharedModelContainer: ModelContainer = {
        let schema = Schema([
            ServiceDogProfile.self,
            TravelDocument.self
        ])
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)

        do {
            return try ModelContainer(for: schema, configurations: [config])
        } catch {
            // If an older local dev schema exists on the Simulator/device, reset and recreate cleanly.
            let url = config.url
            try? FileManager.default.removeItem(at: url)
            try? FileManager.default.removeItem(at: url.deletingPathExtension().appendingPathExtension("sqlite-shm"))
            try? FileManager.default.removeItem(at: url.deletingPathExtension().appendingPathExtension("sqlite-wal"))
            return try! ModelContainer(for: schema, configurations: [config])
        }
    }()

    init() {
        // SwiftUI font modifiers don't reach the navigation bar, so set the title font through UIKit.
        // Only the title text is styled; the bar background is left to the system so Liquid Glass is unaffected.
        UINavigationBar.appearance().titleTextAttributes = [
            .font: GateGuideTextStyle.cardTitle.uiFont,
            .foregroundColor: UIColor.inkPrimary
        ]
    }

    var body: some Scene {
        WindowGroup {
            SplashView()
        }
        .modelContainer(sharedModelContainer)
    }
}
