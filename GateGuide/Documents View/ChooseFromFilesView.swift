//
//  ChooseFromFilesView.swift
//  GateGuide
//
//  Created by Samer Kanbar on 12/3/26.
//

import SwiftUI
import SwiftData
import UniformTypeIdentifiers
import PhotosUI

struct ChooseFromFilesView: View {
    @Environment(\.modelContext) private var modelContext

    let onNavigate: (DocumentsRoute) -> Void
    let onBack: () -> Void
    let onDocumentSaved: (TravelDocument) -> Void

    @State private var showVetSourceDialog = false
    @State private var isShowingCameraScanner = false
    @State private var showSimulatorCameraAlert = false
    @State private var isShowingVetPhotoPicker = false
    @State private var selectedVetPhoto: PhotosPickerItem?

    @State private var isShowingSystemImporter = false
    @State private var pendingImportCategory: DocumentCategory = .uploaded
    @State private var importError: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                GateGuideScreenHeader(
                    eyebrow: "Travel docs / add new",
                    title: "Add Document"
                )
                .padding(.bottom, 6)

                ActionOptionCard(
                    symbolName: "checkmark.seal.text.page",
                    title: "U.S. DOT Service Animal Form",
                    subtitle: "Answer quick questions & sign official OMB 2105-0576 PDF",
                    trailingText: "Fill & Sign"
                ) {
                    onNavigate(.dotFormBuilder(nil))
                }

                ActionOptionCard(
                    symbolName: "cross.case",
                    title: "Vet Records & Rabies Cert",
                    subtitle: "Scan physical paperwork with camera or upload from device",
                    trailingText: "Scan / Add"
                ) {
                    showVetSourceDialog = true
                }

                ActionOptionCard(
                    symbolName: "note.text",
                    title: "Write Trip Notes",
                    subtitle: "Create custom flight, relief area, or vet contact notes",
                    trailingText: "Write"
                ) {
                    onNavigate(.tripNoteEditor(nil))
                }

                ActionOptionCard(
                    symbolName: "folder",
                    title: "Browse iPhone Files",
                    subtitle: "Import existing PDFs or images from Downloads or iCloud",
                    trailingText: "Browse"
                ) {
                    pendingImportCategory = .uploaded
                    isShowingSystemImporter = true
                }

                // Wide Cancel Action featuring a forward arrow (pop to Screen 1)
                GateGuideActionButton(
                    title: "Cancel",
                    style: .secondary,
                    systemImage: "arrow.right"
                ) {
                    onBack()
                }
                .padding(.top, 10)
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 32)
        }
        .background(GateGuideTheme.canvasBackground.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button {
                    onBack()
                } label: {
                    Image(systemName: "chevron.backward")
                        .font(.headline.weight(.bold))
                        .foregroundStyle(GateGuideTheme.forestPrimary)
                }
                .accessibilityLabel("Back to documents")
            }

            ToolbarItem(placement: .topBarTrailing) {
                Text("DTW")
                    .font(.caption.weight(.semibold))
                    .tracking(0.8)
                    .foregroundStyle(GateGuideTheme.inkSecondary)
                    .padding(.horizontal, 6)
            }
        }
        // Disables Default UIKit back buttons to protect our custom flow
        .navigationBarBackButtonHidden(true)
        .confirmationDialog("Add Vet Record", isPresented: $showVetSourceDialog, titleVisibility: .visible) {
            Button("Scan with Camera") {
                if DocumentScannerView.isSupportedOnDevice {
                    isShowingCameraScanner = true
                } else {
                    showSimulatorCameraAlert = true
                }
            }
            Button("Choose from Photo Library") {
                isShowingVetPhotoPicker = true
            }
            Button("Upload PDF / File") {
                pendingImportCategory = .vetRecord
                isShowingSystemImporter = true
            }
            Button("Cancel", role: .cancel) {}
        }
        .alert("Camera Unavailable on Simulator", isPresented: $showSimulatorCameraAlert) {
            Button("Choose from Photo Library") {
                isShowingVetPhotoPicker = true
            }
            Button("Upload PDF / File") {
                pendingImportCategory = .vetRecord
                isShowingSystemImporter = true
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The document camera scanner requires a physical iPhone camera. Use Photo Library or Upload PDF to test on the Simulator.")
        }
        .fullScreenCover(isPresented: $isShowingCameraScanner) {
            DocumentScannerView(
                onScanComplete: { pdfData, pageCount in
                    isShowingCameraScanner = false
                    saveScannedVetPDF(pdfData, pageCount: pageCount)
                },
                onCancel: { isShowingCameraScanner = false },
                onError: { error in
                    isShowingCameraScanner = false
                    importError = error.localizedDescription
                }
            )
            .ignoresSafeArea()
        }
        .photosPicker(isPresented: $isShowingVetPhotoPicker, selection: $selectedVetPhoto, matching: .images)
        .task(id: selectedVetPhoto) {
            guard let selectedVetPhoto else { return }
            if let data = try? await selectedVetPhoto.loadTransferable(type: Data.self) {
                let doc = TravelDocument(
                    title: "Vet Record",
                    fileName: "Vet Record.jpg",
                    category: .vetRecord,
                    utTypeIdentifier: UTType.jpeg.identifier,
                    fileData: data
                )
                modelContext.insert(doc)
                try? modelContext.save()
                onDocumentSaved(doc)
            }
        }
        .fileImporter(
            isPresented: $isShowingSystemImporter,
            allowedContentTypes: [.pdf, .image, .plainText],
            allowsMultipleSelection: false
        ) { result in
            handleSystemFileImport(result, category: pendingImportCategory)
        }
        .alert("Import Failed", isPresented: Binding(
            get: { importError != nil },
            set: { if !$0 { importError = nil } }
        )) {
            Button("OK", role: .cancel) { importError = nil }
        } message: {
            Text(importError ?? "")
        }
    }

    private func saveScannedVetPDF(_ pdfData: Data, pageCount: Int) {
        let title = pageCount > 1 ? "Vet Record (\(pageCount) pages)" : "Vet Record"
        let doc = TravelDocument(
            title: title,
            fileName: "\(title).pdf",
            category: .vetRecord,
            utTypeIdentifier: UTType.pdf.identifier,
            fileData: pdfData
        )
        modelContext.insert(doc)
        try? modelContext.save()
        onDocumentSaved(doc)
    }

    private func handleSystemFileImport(_ result: Result<[URL], Error>, category: DocumentCategory) {
        switch result {
        case .failure(let error):
            importError = error.localizedDescription

        case .success(let urls):
            guard let url = urls.first else { return }
            let hasAccess = url.startAccessingSecurityScopedResource()
            defer {
                if hasAccess { url.stopAccessingSecurityScopedResource() }
            }

            do {
                let data = try Data(contentsOf: url)
                let values = try? url.resourceValues(forKeys: [.contentTypeKey])
                let typeID = values?.contentType?.identifier ?? UTType.pdf.identifier
                let rawName = url.lastPathComponent
                let cleanTitle = url.deletingPathExtension().lastPathComponent

                let document = TravelDocument(
                    title: cleanTitle.isEmpty ? rawName : cleanTitle,
                    fileName: rawName,
                    category: category,
                    utTypeIdentifier: typeID,
                    fileData: data
                )
                modelContext.insert(document)
                try modelContext.save()
                onDocumentSaved(document)
            } catch {
                importError = "Could not read \(url.lastPathComponent): \(error.localizedDescription)"
            }
        }
    }
}

private struct ActionOptionCard: View {
    let symbolName: String
    let title: String
    let subtitle: String
    let trailingText: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(GateGuideTheme.mintTint)
                    .frame(width: 42, height: 42)
                    .overlay {
                        Image(systemName: symbolName)
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(GateGuideTheme.forestPrimary)
                    }

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(GateGuideTheme.inkPrimary)
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(GateGuideTheme.inkSecondary)
                        .lineLimit(2)
                }

                Spacer(minLength: 4)

                Text(trailingText)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(GateGuideTheme.forestPrimary)
            }
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(GateGuideTheme.cardSurface)
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(GateGuideTheme.subtleBorder, lineWidth: 1)
                    )
            )
        }
        .buttonStyle(.plain)
    }
}
