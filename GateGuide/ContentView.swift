//
//  ContentView.swift
//  GateGuide
//
//  Created by Danielle Goldberg on 11/25/26.
//

import SwiftUI
import SwiftData

struct ContentView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var profiles: [ServiceDogProfile]

    var body: some View {
        NavigationStack {
            if let profile = profiles.first {
                ServiceDogFormView(profile: profile)
            } else {
                ProgressView()
                    .onAppear {
                        // Create the single saved profile the first time the app launches.
                        modelContext.insert(ServiceDogProfile())
                    }
            }
        }
    }
}

#Preview {
    ContentView()
        .modelContainer(for: ServiceDogProfile.self, inMemory: true)
}
