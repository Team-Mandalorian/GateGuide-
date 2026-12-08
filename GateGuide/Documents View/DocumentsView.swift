//
//  DocumentsView.swift
//  GateGuide
//
//  Created by Samer Kanbar on 12/3/26.
//

import SwiftUI
import SwiftData
import QuickLook

enum DocumentsRoute: Hashable {
    case addDocument
    case dotFormBuilder(PersistentIdentifier?)
    case tripNoteEditor(PersistentIdentifier?)
}

struct DocumentsView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \TravelDocument.updatedAt, order: .reverse) private var documents: [TravelDocument]

    @State private var navigationPath = NavigationPath()
    @State private var searchText = ""
    @State private var selectedCategory: DocumentCategory? = nil
    @State private var previewURL: URL?
    @State private var documentToRename: TravelDocument?
    @State private var draftTitle = ""
    @State private var errorMessage: String?

    private let gridColumns = [
        GridItem(.flexible(), spacing: 14),
        GridItem(.flexible(), spacing: 14)
    ]

    private var filteredDocuments: [TravelDocument] {
        documents.filter { doc in
            let matchesCategory = (selectedCategory == nil || doc.category == selectedCategory)
            let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
            let matchesSearch = query.isEmpty
                || doc.title.localizedCaseInsensitiveContains(query)
                || doc.category.rawValue.localizedCaseInsensitiveContains(query)
            return matchesCategory && matchesSearch
        }
    }

    var body: some View {
        NavigationStack(path: $navigationPath) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    GateGuideScreenHeader(
                        eyebrow: "Travel docs / required & prep",
                        title: "Documents"
                    )

                    searchBar
                    filterPillsRow

                    if filteredDocuments.isEmpty {
                        emptyStateCard
                    } else {
                        LazyVGrid(columns: gridColumns, spacing: 14) {
                            ForEach(filteredDocuments) { document in
                                DocumentGridCard(
                                    document: document,
                                    onOpen: { openInQuickLook(document) },
                                    onEdit: document.isEditable ? { editDocument(document) } : nil,
                                    onPrint: { document.presentAirPrint() },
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
                        title: "Add Document",
                        style: .primary,
                        systemImage: "plus"
                    ) {
                        navigationPath.append(DocumentsRoute.addDocument)
                    }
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
            .navigationDestination(for: DocumentsRoute.self) { route in
                switch route {
                case .addDocument:
                    ChooseFromFilesView(
                        onNavigate: { nextRoute in
                            navigationPath.append(nextRoute)
                        },
                        onBack: {
                            navigationPath.removeLast()
                        },
                        onDocumentSaved: { savedDoc in
                            returnToDocumentsAndPreview(savedDoc)
                        }
                    )

                case .dotFormBuilder(let existingID):
                    let existingDoc = existingID.flatMap { modelContext.model(for: $0) as? TravelDocument }
                    DOTFormBuilderView(existingDocument: existingDoc) { savedDoc in
                        returnToDocumentsAndPreview(savedDoc)
                    }

                case .tripNoteEditor(let existingID):
                    let existingDoc = existingID.flatMap { modelContext.model(for: $0) as? TravelDocument }
                    TripNoteEditorView(existingDocument: existingDoc) { savedDoc in
                        returnToDocumentsAndPreview(savedDoc)
                    }
                }
            }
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
                        doc.updatedAt = .now
                        try? modelContext.save()
                    }
                }
                documentToRename = nil
            }
            Button("Cancel", role: .cancel) { documentToRename = nil }
        }
        .alert("Unable to Open Document", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private func editDocument(_ document: TravelDocument) {
        switch document.category {
        case .dotForm:
            navigationPath.append(DocumentsRoute.dotFormBuilder(document.persistentModelID))
        case .tripNote:
            navigationPath.append(DocumentsRoute.tripNoteEditor(document.persistentModelID))
        default:
            break
        }
    }

    @MainActor
    private func returnToDocumentsAndPreview(_ document: TravelDocument) {
        selectedCategory = nil
        searchText = ""
        navigationPath = NavigationPath()

        Task {
            try? await Task.sleep(for: .milliseconds(350))
            openInQuickLook(document)
        }
    }

    private var searchBar: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(GateGuideTheme.forestPrimary)

            TextField("Search saved documents", text: $searchText)
                .font(.subheadline)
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

    private var filterPillsRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                filterChip(title: "All", isSelected: selectedCategory == nil) {
                    selectedCategory = nil
                }
                ForEach(DocumentCategory.allCases) { category in
                    filterChip(title: category.rawValue, isSelected: selectedCategory == category) {
                        selectedCategory = (selectedCategory == category) ? nil : category
                    }
                }
            }
        }
    }

    private func filterChip(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(isSelected ? .white : GateGuideTheme.forestPrimary)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(
                    Capsule()
                        .fill(isSelected ? GateGuideTheme.forestPrimary : GateGuideTheme.mintTint)
                )
        }
        .buttonStyle(.plain)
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

            Text(documents.isEmpty ? "No documents saved yet" : "No matching documents")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(GateGuideTheme.inkPrimary)

            Text(documents.isEmpty
                 ? "Fill & sign your official 4-page U.S. DOT Service Animal Form, scan vet records with your camera, or add trip notes."
                 : "Try clearing your search or switching category filters.")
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
    let onEdit: (() -> Void)?
    let onPrint: () -> Void
    let onRename: () -> Void
    let onDelete: () -> Void

    private var shareItem: ShareableDocumentFile {
        ShareableDocumentFile(
            data: document.fileData,
            fileName: document.sanitizedFileName,
            contentType: document.utType
        )
    }

    var body: some View {
        Button(action: onOpen) {
            VStack(alignment: .leading, spacing: 10) {
                ZStack(alignment: .topTrailing) {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(GateGuideTheme.mintTint)
                        .frame(height: 92)
                        .overlay {
                            Image(systemName: document.symbolName)
                                .font(.system(size: 24, weight: .medium))
                                .foregroundStyle(GateGuideTheme.forestPrimary)
                        }

                    Text(document.category.rawValue)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(GateGuideTheme.forestPrimary)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(.white.opacity(0.9)))
                        .padding(6)
                }

                HStack(spacing: 6) {
                    Text(document.title)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(GateGuideTheme.inkPrimary)
                        .lineLimit(1)

                    Spacer(minLength: 0)

                    Menu {
                        Button("Open Preview", systemImage: "eye", action: onOpen)
                        if let onEdit {
                            Button("Edit Content", systemImage: "square.and.pencil", action: onEdit)
                        }
                        ShareLink(item: shareItem, preview: SharePreview(document.title, image: Image(systemName: document.symbolName))) {
                            Label("Share / AirDrop", systemImage: "square.and.arrow.up")
                        }
                        Button("Print", systemImage: "printer", action: onPrint)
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
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(document.title), \(document.category.rawValue)")
        .accessibilityHint("Double tap to view, edit, print, or share")
    }
}
