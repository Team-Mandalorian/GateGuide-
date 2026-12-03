//
//  ChooseFromFilesView.swift
//  GateGuide
//
//  Created by Samer Kanbar on 12/3/26.
//

import SwiftUI
import SwiftData
import UniformTypeIdentifiers

struct ChooseFromFilesView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var searchText = ""
    @State private var isShowingSystemImporter = false
    @State private var isShowingCameraScanner = false
    @State private var importError: String?

    private var filteredTemplates: [SampleTravelDocuments.Template] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return SampleTravelDocuments.availableTemplates }
        return SampleTravelDocuments.availableTemplates.filter {
            $0.fileName.localizedCaseInsensitiveContains(query)
                || $0.displayTitle.localizedCaseInsensitiveContains(query)
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                GateGuideScreenHeader(
                    eyebrow: "Documents / sample picker",
                    title: "Choose from Files"
                )
                .padding(.bottom, 6)

                // Row 1: Search Files
                searchRow

                // Row 2: Scan Document with Camera (VisionKit -> Multi-page PDF)
                if DocumentScannerView.isAvailable {
                    PickerRowCard(
                        symbolName: "doc.viewfinder",
                        title: "Scan Document",
                        trailingText: "Camera PDF",
                        action: { isShowingCameraScanner = true }
                    )
                }

                // Row 3: Downloads -> Launches native iOS Files App (.fileImporter)
                PickerRowCard(
                    symbolName: "arrow.down",
                    title: "Downloads",
                    trailingText: "Browse iPhone",
                    action: { isShowingSystemImporter = true }
                )

                // Rows 4 & 5: Sample DTW travel documents ("Airline form.pdf", "Trip notes.jpg")
                ForEach(filteredTemplates) { template in
                    PickerRowCard(
                        symbolName: template.symbolName,
                        title: template.fileName,
                        trailingText: "Add",
                        action: { importSampleTemplate(template) }
                    )
                }

                if filteredTemplates.isEmpty {
                    Text("No matching sample files. Tap Scan Document or Downloads to add any PDF or image.")
                        .font(.footnote)
                        .foregroundStyle(GateGuideTheme.inkSecondary)
                        .padding(.vertical, 8)
                }

                // Bottom secondary Cancel -> button matching team wireframe
                GateGuideActionButton(
                    title: "Cancel",
                    style: .secondary
                ) {
                    dismiss()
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
            // Native Liquid Glass Back button appears automatically on leading side
            GateGuideBrandToolbar(airportCode: "DTW", showBrandLeading: false)
        }
        .fullScreenCover(isPresented: $isShowingCameraScanner) {
            DocumentScannerView(
                onScanComplete: { pdfData, pageCount in
                    isShowingCameraScanner = false
                    saveScannedPDF(pdfData, pageCount: pageCount)
                },
                onCancel: {
                    isShowingCameraScanner = false
                },
                onError: { error in
                    isShowingCameraScanner = false
                    importError = error.localizedDescription
                }
            )
            .ignoresSafeArea()
        }
        .fileImporter(
            isPresented: $isShowingSystemImporter,
            allowedContentTypes: [.pdf, .image, .plainText],
            allowsMultipleSelection: false
        ) { result in
            handleSystemFileImport(result)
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

    private var searchRow: some View {
        HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(GateGuideTheme.mintTint)
                .frame(width: 34, height: 34)
                .overlay {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(GateGuideTheme.forestPrimary)
                }

            TextField("Search Files", text: $searchText)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(GateGuideTheme.inkPrimary)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()

            if !searchText.isEmpty {
                Button {
                    searchText = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(GateGuideTheme.inkSecondary)
                }
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.horizontal, 12)
        .frame(minHeight: 54)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(GateGuideTheme.cardSurface)
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(GateGuideTheme.subtleBorder, lineWidth: 1)
                )
        )
    }

    private func saveScannedPDF(_ pdfData: Data, pageCount: Int) {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d, h:mm a"
        let timestamp = formatter.string(from: .now)
        let title = pageCount > 1 ? "Scanned Form (\(pageCount)p)" : "Scanned Form \(timestamp)"

        let document = TravelDocument(
            title: title,
            fileName: "\(title).pdf",
            utTypeIdentifier: UTType.pdf.identifier,
            fileData: pdfData
        )
        modelContext.insert(document)
        try? modelContext.save()
        dismiss()
    }

    private func importSampleTemplate(_ template: SampleTravelDocuments.Template) {
        guard let doc = SampleTravelDocuments.makeDocument(from: template) else { return }
        modelContext.insert(doc)
        try? modelContext.save()
        dismiss()
    }

    private func handleSystemFileImport(_ result: Result<[URL], Error>) {
        switch result {
        case .failure(let error):
            importError = error.localizedDescription

        case .success(let urls):
            guard let url = urls.first else { return }

            let hasAccess = url.startAccessingSecurityScopedResource()
            defer {
                if hasAccess {
                    url.stopAccessingSecurityScopedResource()
                }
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
                    utTypeIdentifier: typeID,
                    fileData: data
                )
                modelContext.insert(document)
                try modelContext.save()
                dismiss()
            } catch {
                importError = "Could not read \(url.lastPathComponent): \(error.localizedDescription)"
            }
        }
    }
}

private struct PickerRowCard: View {
    let symbolName: String
    let title: String
    let trailingText: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(GateGuideTheme.mintTint)
                    .frame(width: 34, height: 34)
                    .overlay {
                        Image(systemName: symbolName)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(GateGuideTheme.forestPrimary)
                    }

                Text(title)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(GateGuideTheme.inkPrimary)
                    .lineLimit(1)

                Spacer()

                Text(trailingText)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(GateGuideTheme.inkSecondary)
            }
            .padding(.horizontal, 12)
            .frame(minHeight: 54)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(GateGuideTheme.cardSurface)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(GateGuideTheme.subtleBorder, lineWidth: 1)
                    )
            )
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title), \(trailingText)")
    }
}
