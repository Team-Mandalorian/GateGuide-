//
//  ServiceDogSummaryView.swift
//  GateGuide
//

import SwiftUI

/// Shows the user's entries filled into a paragraph, along with the ID card image.
struct ServiceDogSummaryView: View {
    let profile: ServiceDogProfile

    /// Decoded off the main thread once, instead of on every render.
    @State private var idCardImage: UIImage?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                // The user's entries are bolded so they stand out in the paragraph.
                Text("This is my service dog, **\(profile.dogName)**. \(profile.dogName) was trained by **\(profile.trainingOrganization)** to perform tasks that assist me with my disability. A copy of \(profile.dogName)'s identification card is shown below.")
                    .font(.body)

                if let idCardImage {
                    Image(uiImage: idCardImage)
                        .resizable()
                        .scaledToFit()
                        .clipShape(.rect(cornerRadius: 12))
                        .accessibilityLabel("\(profile.dogName)'s ID card")
                }
            }
            .padding()
        }
        .navigationTitle(profile.dogName)
        .task(id: profile.idCardImageData) {
            guard let data = profile.idCardImageData else {
                idCardImage = nil
                return
            }
            idCardImage = await UIImage(data: data)?.byPreparingForDisplay()
        }
    }
}
