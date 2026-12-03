//
//  DocumentsView.swift
//  GateGuide
//
//  Created by Samer Kanbar on 12/3/26.
//

import SwiftUI
import SwiftData
import QuickLook

struct DocumentsView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \TravelDocument.createdAt, order: .reverse) private var documents: [TravelDocument]

    @State private var showPickerScreen = false
    @State private var previewURL: URL?
    @State private var documentToRename: TravelDocument?
    @State private var draftTitle = ""
    @State private var errorMessage: String?

    private let gridColumns = [
        GridItem(.flexible(), spacing: 14),
        GridItem(.flexible(), spacing: 14)
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                GateGuideScreenHeader(
                    eyebrow: "Trip prep / optional",
                    title: "Documents"
                )

                if documents.isEmpty {
                    emptyStateCard
                } else {
                    LazyVGrid(columns: gridColumns, spacing: 14) {
                        ForEach(documents) { document in
                            DocumentGridCard(
                                document: document,
                                onOpen: { openInQuickLook(document) },
                                onRename: {
                                    documentToRename = document
                                    draftTitle = document.title
                                },
                                onDelete: { deleteDocument(document) }
                            )
                        }
                    }
                }

                GateGuideActionButton(
                    title: "Add from Files",
                    style: .primary
                ) {
                    showPickerScreen = true
                }
                .padding(.top, 4)
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 32)
        }
        .background(GateGuideTheme.canvasBackground.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            GateGuideBrandToolbar(airportCode: "DTW", showBrandLeading: true)
        }
        .navigationDestination(isPresented: $showPickerScreen) {
            ChooseFromFilesView()
        }
        .quickLookPreview($previewURL)
        .alert("Rename Document", isPresented: Binding(
            get: { documentToRename != nil },
            set: { if !$0 { documentToRename = nil } }
        )) {
            TextField("Document name", text: $draftTitle)
            Button("Save") {
                if let doc = documentToRename {
                    let trimmed = draftTitle.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !trimmed.isEmpty {
                        doc.title = trimmed
                        try? modelContext.save()
                    }
                }
                documentToRename = nil
            }
            Button("Cancel", role: .cancel) {
                documentToRename = nil
            }
        }
        .alert("Unable to Open Document", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
        .task {
            SampleTravelDocuments.seedIfNeeded(in: modelContext, existingCount: documents.count)
        }
    }

    private var emptyStateCard: some View {
        VStack(spacing: 10) {
            Image(systemName: "doc.badge.plus")
                .font(.system(size: 28, weight: .medium))
                .foregroundStyle(GateGuideTheme.forestPrimary)
                .frame(width: 52, height: 52)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(GateGuideTheme.mintTint)
                )

            Text("No travel documents yet")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(GateGuideTheme.inkPrimary)

            Text("Scan physical forms or import airline service animal records offline for quick access at DTW.")
                .font(.footnote)
                .foregroundStyle(GateGuideTheme.inkSecondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28)
        .padding(.horizontal, 16)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(GateGuideTheme.cardSurface)
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(GateGuideTheme.subtleBorder, lineWidth: 1)
                )
        )
    }

    private func openInQuickLook(_ document: TravelDocument) {
        do {
            previewURL = try document.writeTemporaryPreviewURL()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func deleteDocument(_ document: TravelDocument) {
        withAnimation(.snappy) {
            modelContext.delete(document)
            try? modelContext.save()
        }
    }
}

private struct DocumentGridCard: View {
    let document: TravelDocument
    let onOpen: () -> Void
    let onRename: () -> Void
    let onDelete: () -> Void

    var body: some View {
        Button(action: onOpen) {
            VStack(alignment: .leading, spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(GateGuideTheme.mintTint)
                        .frame(height: 92)

                    Image(systemName: document.symbolName)
                        .font(.system(size: 22, weight: .medium))
                        .foregroundStyle(GateGuideTheme.forestPrimary)
                }

                HStack(spacing: 6) {
                    Text(document.title)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(GateGuideTheme.inkPrimary)
                        .lineLimit(1)

                    Spacer(minLength: 0)

                    Menu {
                        Button("Open Preview", systemImage: "eye", action: onOpen)
                        Button("Rename", systemImage: "pencil", action: onRename)
                        Divider()
                        Button("Delete", systemImage: "trash", role: .destructive, action: onDelete)
                    } label: {
                        Image(systemName: "ellipsis")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(GateGuideTheme.inkSecondary)
                            .frame(width: 28, height: 28)
                            .contentShape(Rectangle())
                    }
                }
            }
            .padding(10)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(GateGuideTheme.cardSurface)
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(GateGuideTheme.subtleBorder, lineWidth: 1)
                    )
            )
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button("Open Preview", systemImage: "eye", action: onOpen)
            Button("Rename", systemImage: "pencil", action: onRename)
            Divider()
            Button("Delete", systemImage: "trash", role: .destructive, action: onDelete)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(document.title), \(document.kindLabel)")
        .accessibilityHint("Double tap to view document")
    }
}
