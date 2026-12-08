//
//  ServiceDogSummaryView.swift
//  GateGuide
//

import SwiftUI

/// Shows the user's entries filled into a paragraph, along with the ID card image.
struct ServiceDogSummaryView: View {
    let profile: ServiceDogProfile

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                // The user's entries are bolded so they stand out in the paragraph.
                Text("This is my service dog, **\(profile.dogName)**. \(profile.dogName) was trained by **\(profile.trainingOrganization)** to perform tasks that assist me with my disability. A copy of \(profile.dogName)'s identification card is shown below.")
                    .font(.body)

                if let data = profile.idCardImageData, let uiImage = UIImage(data: data) {
                    Image(uiImage: uiImage)
                        .resizable()
                        .scaledToFit()
                        .clipShape(.rect(cornerRadius: 12))
                        .accessibilityLabel("\(profile.dogName)'s ID card")
                }
            }
            .padding()
        }
        .navigationTitle(profile.dogName)
    }
}
