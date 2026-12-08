//
//  ServiceDogSummaryView.swift
//  GateGuide
//

import SwiftUI
import SwiftData

/// Shows the user's entries filled into a paragraph, along with the ID card image.
struct ServiceDogSummaryView: View {
    let profile: ServiceDogProfile

    /// Decoded off the main thread once, instead of on every render.
    @State private var idCardImage: UIImage?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                GateGuideScreenHeader(
                    eyebrow: "Service dog · Show to TSA officer",
                    title: profile.dogName
                )

                // One dark panel shown to the officer: the statement on top, the ID card below it.
                VStack(alignment: .leading, spacing: 24) {
                    // Sized to read at a glance at the default text size, and still scales with Dynamic Type.
                    Text("This is my service dog, \(profile.dogName). \(profile.dogName) was trained by \(profile.trainingOrganization) to perform tasks that assist me with my disability. A copy of \(profile.dogName)'s identification card is shown below.")
                        .font(.custom("SourceSans3-Medium", size: 22, relativeTo: .title2))
                        .foregroundStyle(statementText)
                        .lineSpacing(5)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    if let idCardImage {
                        Image(uiImage: idCardImage)
                            .resizable()
                            .scaledToFit()
                            .clipShape(.rect(cornerRadius: 12, style: .continuous))
                            .accessibilityLabel("\(profile.dogName)'s ID card")
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 24)
                .padding(.bottom, 20)
                .background(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .fill(statementBackground)
                )
            }
            .padding(.horizontal, 20)
            .padding(.top, 4)
            .padding(.bottom, 32)
        }
        .background(GateGuideTheme.canvasBackground.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            GateGuideBrandToolbar(airportCode: "DTW", showBrandLeading: false)
        }
        .task(id: profile.idCardImageData) {
            guard let data = profile.idCardImageData else {
                idCardImage = nil
                return
            }
            idCardImage = await UIImage(data: data)?.byPreparingForDisplay()
        }
    }

    private let statementBackground = Color(red: 0.075, green: 0.165, blue: 0.208) // #132A35
    private let statementText = Color(red: 0.961, green: 0.953, blue: 0.933)       // #F5F3EE
}

#Preview {
    // SwiftData models need a container, so use a throwaway in-memory one with sample data.
    let container = try! ModelContainer(
        for: ServiceDogProfile.self,
        configurations: ModelConfiguration(isStoredInMemoryOnly: true)
    )
    let profile = ServiceDogProfile(dogName: "Biscuit", trainingOrganization: "Canine Companions")
    container.mainContext.insert(profile)

    return NavigationStack {
        ServiceDogSummaryView(profile: profile)
    }
    .modelContainer(container)
}
