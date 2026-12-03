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
    @State private var selectedTab: GateGuideTab = .documents

    var body: some View {
        TabView(selection: $selectedTab) {
            Tab("Navigate", systemImage: "location.north.fill", value: .navigate) {
                // Swap RouteTestView() with Teammate 1's final NavigateView() when ready
                RouteTestView()
            }

            Tab("Show TSA", systemImage: "checkmark.shield.fill", value: .showTSA) {
                NavigationStack {
                    if let profile = profiles.first {
                        ServiceDogFormView(profile: profile)
                    } else {
                        ProgressView()
                            .onAppear {
                                modelContext.insert(ServiceDogProfile())
                            }
                    }
                }
            }

            Tab("Documents", systemImage: "doc.text.fill", value: .documents) {
                NavigationStack {
                    DocumentsView()
                }
            }
        }
        .tint(GateGuideTheme.forestPrimary)
        .tabBarMinimizeBehavior(.onScrollDown)
    }
}

#Preview {
    ContentView()
        .modelContainer(for: [ServiceDogProfile.self, TravelDocument.self], inMemory: true)
}
