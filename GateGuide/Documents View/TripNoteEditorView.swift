//
//  TripNoteEditorView.swift
//  GateGuide
//
//  Created by Samer Kanbar on 12/3/26.
//

import SwiftUI
import SwiftData
import UniformTypeIdentifiers
import UIKit

struct TripNoteEditorView: View {
    @Environment(\.modelContext) private var modelContext

    let existingDocument: TravelDocument?
    let onDocumentSaved: (TravelDocument) -> Void

    @State private var noteTitle = ""
    @State private var noteBody = ""
    @State private var didLoadInitialValues = false

    init(
        existingDocument: TravelDocument? = nil,
        onDocumentSaved: @escaping (TravelDocument) -> Void
    ) {
        self.existingDocument = existingDocument
        self.onDocumentSaved = onDocumentSaved
    }

    private var canSave: Bool {
        !noteBody.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                GateGuideScreenHeader(
                    eyebrow: "Personal travel memo",
                    title: existingDocument == nil ? "Trip Notes" : "Edit Trip Notes"
                )

                TextField("Title (e.g., Gate, Ticket, & Relief Plan)", text: $noteTitle)
                    .font(.subheadline.weight(.medium))
                    .padding(.horizontal, 14)
                    .frame(minHeight: 48)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(GateGuideTheme.cardSurface)
                            .overlay(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .stroke(GateGuideTheme.subtleBorder, lineWidth: 1)
                            )
                    )

                ZStack(alignment: .topLeading) {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(GateGuideTheme.cardSurface)
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(GateGuideTheme.subtleBorder, lineWidth: 1)
                        )

                    if noteBody.isEmpty {
                        Text("Write flight numbers, relief area reminders, feeding schedule, or emergency vet contacts…")
                            .font(.subheadline)
                            .foregroundStyle(GateGuideTheme.inkSecondary)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 14)
                            .allowsHitTesting(false)
                    }

                    TextEditor(text: $noteBody)
                        .font(.subheadline)
                        .scrollContentBackground(.hidden)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .frame(minHeight: 220)
                }

                GateGuideActionButton(
                    title: existingDocument == nil ? "Save Trip Notes" : "Update Trip Notes",
                    style: .primary,
                    systemImage: "checkmark"
                ) {
                    saveTripNote()
                }
                .opacity(canSave ? 1.0 : 0.45)
                .disabled(!canSave)
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 32)
        }
        .background(GateGuideTheme.canvasBackground.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            GateGuideBrandToolbar(airportCode: "DTW", showBrandLeading: false)
        }
        .onAppear {
            guard !didLoadInitialValues else { return }
            didLoadInitialValues = true
            if let existingDocument,
               let payloadData = existingDocument.structuredPayload,
               let saved = try? JSONDecoder().decode(TripNotePayload.self, from: payloadData) {
                noteTitle = saved.title
                noteBody = saved.body
            }
        }
    }

    @MainActor
    private func saveTripNote() {
        let trimmedTitle = noteTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalTitle = trimmedTitle.isEmpty ? "Trip Notes" : trimmedTitle
        let trimmedBody = noteBody.trimmingCharacters(in: .whitespacesAndNewlines)

        let payload = TripNotePayload(title: finalTitle, body: trimmedBody)
        let encodedPayload = try? JSONEncoder().encode(payload)
        let pdfData = renderTripNotePDF(title: finalTitle, body: trimmedBody)

        if let existingDocument {
            existingDocument.title = finalTitle
            existingDocument.fileName = "\(finalTitle).pdf"
            existingDocument.fileData = pdfData
            existingDocument.structuredPayload = encodedPayload
            existingDocument.updatedAt = .now
            try? modelContext.save()
            onDocumentSaved(existingDocument)
        } else {
            let doc = TravelDocument(
                title: finalTitle,
                fileName: "\(finalTitle).pdf",
                category: .tripNote,
                utTypeIdentifier: UTType.pdf.identifier,
                fileData: pdfData,
                structuredPayload: encodedPayload
            )
            modelContext.insert(doc)
            try? modelContext.save()
            onDocumentSaved(doc)
        }
    }

    private func renderTripNotePDF(title: String, body: String) -> Data {
        let pageRect = CGRect(x: 0, y: 0, width: 612, height: 792)
        let margin: CGFloat = 48
        let contentWidth = pageRect.width - (margin * 2)

        let dateFormatter = DateFormatter()
        dateFormatter.dateStyle = .medium
        dateFormatter.timeStyle = .short
        let subtitle = "GateGuide • DTW Travel Note • \(dateFormatter.string(from: .now))"

        let titleAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.boldSystemFont(ofSize: 22),
            .foregroundColor: UIColor(red: 0.059, green: 0.298, blue: 0.227, alpha: 1)
        ]
        let subtitleAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 11, weight: .medium),
            .foregroundColor: UIColor.darkGray
        ]
        let bodyAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 14),
            .foregroundColor: UIColor.black
        ]

        return UIGraphicsPDFRenderer(bounds: pageRect).pdfData { ctx in
            ctx.beginPage()
            var y: CGFloat = 48

            let titleNS = title as NSString
            let titleSize = titleNS.boundingRect(
                with: CGSize(width: contentWidth, height: .greatestFiniteMagnitude),
                options: [.usesLineFragmentOrigin, .usesFontLeading],
                attributes: titleAttrs,
                context: nil
            )
            titleNS.draw(in: CGRect(x: margin, y: y, width: contentWidth, height: ceil(titleSize.height)), withAttributes: titleAttrs)
            y += ceil(titleSize.height) + 6

            subtitle.draw(in: CGRect(x: margin, y: y, width: contentWidth, height: 18), withAttributes: subtitleAttrs)
            y += 28

            let framesetter = CTFramesetterCreateWithAttributedString(
                NSAttributedString(string: body, attributes: bodyAttrs)
            )
            var currentIndex = 0
            let totalLength = body.utf16.count

            while currentIndex < totalLength {
                let availableHeight = pageRect.height - margin - y
                let cg = ctx.cgContext
                cg.saveGState()
                cg.textMatrix = .identity
                cg.translateBy(x: 0, y: pageRect.height)
                cg.scaleBy(x: 1.0, y: -1.0)

                let ctRect = CGRect(x: margin, y: margin, width: contentWidth, height: availableHeight)
                let ctPath = CGPath(rect: ctRect, transform: nil)
                let ctFrame = CTFramesetterCreateFrame(framesetter, CFRangeMake(currentIndex, 0), ctPath, nil)
                CTFrameDraw(ctFrame, cg)
                cg.restoreGState()

                let visibleRange = CTFrameGetVisibleStringRange(ctFrame)
                guard visibleRange.length > 0 else { break }
                currentIndex += visibleRange.length

                if currentIndex < totalLength {
                    ctx.beginPage()
                    y = margin
                }
            }
        }
    }
}
