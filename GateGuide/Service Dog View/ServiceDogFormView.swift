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
    @State private var showPhotoPicker = false
    @State private var showSummary = false
    /// Decoded ID card, cached so typing in the text fields doesn't re-decode the image every render.
    @State private var idCardImage: UIImage?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                GateGuideScreenHeader(
                    eyebrow: "Help TSA understand your scenario",
                    title: "Show TSA"
                )

                sectionLabel("Service Dog")
                VStack(spacing: 10) {
                    themedField("Dog's name", text: $profile.dogName, systemImage: "pawprint")
                        .textContentType(.name)
                    themedField("Training organization", text: $profile.trainingOrganization, systemImage: "building.2")
                        .textContentType(.organizationName)
                }

                sectionLabel("ID Card")
                idCardCard

                // Edits save automatically, so this just opens the summary to show the officer.
                GateGuideActionButton(title: "Show to TSA", style: .primary) {
                    showSummary = true
                }
                .disabled(!profile.isComplete)
                .opacity(profile.isComplete ? 1 : 0.45)
                .padding(.top, 4)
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
        .photosPicker(isPresented: $showPhotoPicker, selection: $selectedPhoto, matching: .images)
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

    private func sectionLabel(_ text: String) -> some View {
        Text(text.uppercased())
            .font(.caption2.weight(.semibold))
            .tracking(0.9)
            .foregroundStyle(GateGuideTheme.inkSecondary)
            .padding(.top, 4)
            .accessibilityAddTraits(.isHeader)
    }

    /// Text field styled to match the Documents search bar.
    private func themedField(_ prompt: String, text: Binding<String>, systemImage: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: systemImage)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(GateGuideTheme.forestPrimary)
                .frame(width: 20)
                .accessibilityHidden(true)

            TextField(prompt, text: text)
                .font(.subheadline)
                .foregroundStyle(GateGuideTheme.inkPrimary)
        }
        .padding(.horizontal, 12)
        .frame(minHeight: 44)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(GateGuideTheme.cardSurface)
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(GateGuideTheme.subtleBorder, lineWidth: 1)
                )
        )
    }

    private var idCardCard: some View {
        VStack(spacing: 12) {
            if let idCardImage {
                Image(uiImage: idCardImage)
                    .resizable()
                    .scaledToFit()
                    .clipShape(.rect(cornerRadius: 12, style: .continuous))
                    .accessibilityLabel("Service dog ID card")
            } else {
                VStack(spacing: 10) {
                    Image(systemName: "person.text.rectangle")
                        .font(.system(size: 28, weight: .medium))
                        .foregroundStyle(GateGuideTheme.forestPrimary)
                        .frame(width: 52, height: 52)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(GateGuideTheme.mintTint)
                        )
                        .accessibilityHidden(true)

                    Text("No ID card uploaded")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(GateGuideTheme.inkPrimary)

                    Text("Add a photo of your dog's service animal ID so you can show it at the checkpoint.")
                        .font(.footnote)
                        .foregroundStyle(GateGuideTheme.inkSecondary)
                        .multilineTextAlignment(.center)
                }
                .padding(.vertical, 12)
            }

            GateGuideActionButton(
                title: profile.idCardImageData == nil ? "Upload ID card" : "Replace ID card",
                style: .secondary,
                systemImage: "photo.badge.plus"
            ) {
                showPhotoPicker = true
            }

            if profile.idCardImageData != nil {
                Button(role: .destructive) {
                    profile.idCardImageData = nil
                    selectedPhoto = nil
                } label: {
                    Label("Remove ID card", systemImage: "trash")
                        .font(.footnote.weight(.semibold))
                }
                .tint(.red)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(GateGuideTheme.cardSurface)
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(GateGuideTheme.subtleBorder, lineWidth: 1)
                )
        )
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

    // NavigationStack so the toolbar and summary navigation work like in the app.
    return NavigationStack {
        ServiceDogFormView(profile: profile)
    }
    .modelContainer(container)
}
