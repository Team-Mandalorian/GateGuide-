//
//  ServiceDogFormView.swift
//  GateGuide
//

import SwiftUI
import PhotosUI

/// Form where the user enters their service dog's name, training organization, and ID card photo.
/// Edits are written straight to the SwiftData model, so they persist automatically.
struct ServiceDogFormView: View {
    @Bindable var profile: ServiceDogProfile

    @State private var selectedPhoto: PhotosPickerItem?
    @State private var showSummary = false

    var body: some View {
        GateGuideScreenHeader(
            eyebrow: "Help TSA understand your scenario",
            title: "Share TSA"
        )
        Form {
            Section("Service Dog") {
                TextField("Dog's name", text: $profile.dogName)
                    .textContentType(.name)
                    
                TextField("Training organization", text: $profile.trainingOrganization)
                    .textContentType(.organizationName)
            }

            Section("ID Card") {
                if let data = profile.idCardImageData, let uiImage = UIImage(data: data) {
                    Image(uiImage: uiImage)
                        .resizable()
                        .scaledToFit()
                        .clipShape(.rect(cornerRadius: 8))
                        .accessibilityLabel("Service dog ID card")
                }

                PhotosPicker(selection: $selectedPhoto, matching: .images) {
                    Label(
                        profile.idCardImageData == nil ? "Upload ID card" : "Replace ID card",
                        systemImage: "photo.badge.plus"
                    )
                }

                if profile.idCardImageData != nil {
                    Button("Remove ID card", role: .destructive) {
                        profile.idCardImageData = nil
                        selectedPhoto = nil
                    }
                }
            }

            Section {
                Button("Continue") {
                    showSummary = true
                }
                .disabled(!profile.isComplete)
            }
        }
        .navigationTitle("Service Dog Info")
        .navigationDestination(isPresented: $showSummary) {
            ServiceDogSummaryView(profile: profile)
        }
        .task(id: selectedPhoto) {
            // Load the picked photo's data and save it to the profile.
            guard let selectedPhoto else { return }
            if let data = try? await selectedPhoto.loadTransferable(type: Data.self) {
                profile.idCardImageData = data
            }
        }
    }
}

//#Preview {
//    ServiceDogFormView(profile: null);
//}
