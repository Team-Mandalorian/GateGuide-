//
//  ContentView.swift
//  GateGuide
//
//  Created by Danielle Goldberg on 11/25/26.
//

import SwiftUI
import SwiftData

enum GateGuideTab: Hashable {
    case navigate
    case showTSA
    case documents
}

struct ContentView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var profiles: [ServiceDogProfile]
    @State private var selectedTab: GateGuideTab = .navigate

    var body: some View {
        TabView(selection: $selectedTab) {
            Tab("Navigate", systemImage: "map", value: .navigate) {
                // GateMapView manages its own NavigationStack(path:)
                GateMapView()
            }

            Tab("Show TSA", systemImage: "person.text.rectangle", value: .showTSA) {
                NavigationStack {
                    if let profile = profiles.first {
                        ServiceDogFormView(profile: profile)
                    } else {
                        ProgressView("Setting up profile…")
                            .task {
                                ensureDefaultProfile()
                            }
                    }
                }
            }

            Tab("Documents", systemImage: "text.page", value: .documents) {
                // DocumentsView manages its own NavigationStack(path:)
                DocumentsView()
            }
        }
        .tint(GateGuideTheme.forestPrimary)
        .tabBarMinimizeBehavior(.onScrollDown)
        .task {
            ensureDefaultProfile()
        }
    }

    @MainActor
    private func ensureDefaultProfile() {
        guard profiles.isEmpty else { return }
        modelContext.insert(ServiceDogProfile())
        try? modelContext.save()
    }
}

#Preview {
    ContentView()
        .modelContainer(for: [ServiceDogProfile.self, TravelDocument.self], inMemory: true)
}
