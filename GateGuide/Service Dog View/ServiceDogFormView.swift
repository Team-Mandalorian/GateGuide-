//
//  ServiceDogFormView.swift
//  GateGuide
//

import SwiftUI
import PhotosUI
import ImageIO
import SwiftData

/// Form where the user enters their service dog's name, training organization, and ID card photo.
/// Edits are written straight to the SwiftData model, so they persist automatically.
struct ServiceDogFormView: View {
    @Bindable var profile: ServiceDogProfile

    @State private var selectedPhoto: PhotosPickerItem?
    @State private var showSummary = false
    /// Decoded ID card, cached so typing in the text fields doesn't re-decode the image every render.
    @State private var idCardImage: UIImage?

    var body: some View {
        GateGuideScreenHeader(
            eyebrow: "Help TSA understand your scenario",
            title: "Show TSA"
        )
        Form {
            Section("Service Dog") {
                TextField("Dog's name", text: $profile.dogName)
                    .textContentType(.name)
                    
                TextField("Training organization", text: $profile.trainingOrganization)
                    .textContentType(.organizationName)
            }

            Section("ID Card") {
                if let idCardImage {
                    Image(uiImage: idCardImage)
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
                Button("Save") {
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
            // Load the picked photo, shrink it, and save it to the profile.
            guard let selectedPhoto else { return }
            if let data = try? await selectedPhoto.loadTransferable(type: Data.self) {
                profile.idCardImageData = await downscaledIDCardData(from: data) ?? data
            }
        }
        .task(id: profile.idCardImageData) {
            guard let data = profile.idCardImageData else {
                idCardImage = nil
                return
            }
            // Shrink ID cards saved at full resolution before this change.
            // Reassigning the data re-runs this task with the smaller image.
            if data.count > maxStoredIDCardBytes, let smaller = await downscaledIDCardData(from: data) {
                profile.idCardImageData = smaller
                return
            }
            idCardImage = await UIImage(data: data)?.byPreparingForDisplay()
        }
    }
}

/// Saved ID cards larger than this are assumed to be full-resolution originals.
private let maxStoredIDCardBytes = 1_000_000

/// Resizes the image so its longest side is at most `maxPixelSize` and re-encodes it as JPEG.
/// That's plenty to read an ID card, and far smaller than a full-resolution camera photo.
/// Runs off the main actor so picking a photo doesn't freeze the UI.
@concurrent
private func downscaledIDCardData(from data: Data, maxPixelSize: Int = 1600) async -> Data? {
    let sourceOptions: [CFString: Any] = [kCGImageSourceShouldCache: false]
    guard let source = CGImageSourceCreateWithData(data as CFData, sourceOptions as CFDictionary) else {
        return nil
    }
    // ImageIO downsamples while decoding, so the full-size image is never held in memory.
    // WithTransform applies the photo's EXIF orientation so the result isn't rotated.
    let thumbnailOptions: [CFString: Any] = [
        kCGImageSourceCreateThumbnailFromImageAlways: true,
        kCGImageSourceCreateThumbnailWithTransform: true,
        kCGImageSourceThumbnailMaxPixelSize: maxPixelSize
    ]
    guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, thumbnailOptions as CFDictionary) else {
        return nil
    }
    return UIImage(cgImage: cgImage).jpegData(compressionQuality: 0.8)
}

#Preview {
    // SwiftData models need a container, so use a throwaway in-memory one with sample data.
    let container = try! ModelContainer(
        for: ServiceDogProfile.self,
        configurations: ModelConfiguration(isStoredInMemoryOnly: true)
    )
    let profile = ServiceDogProfile(dogName: "Biscuit", trainingOrganization: "Canine Companions")
    container.mainContext.insert(profile)

    // NavigationStack so the title and Continue navigation work like in the app.
    return NavigationStack {
        ServiceDogFormView(profile: profile)
    }
    .modelContainer(container)
}
