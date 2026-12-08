//
//  DOTOfficialPDFService.swift
//  GateGuide
//
//  Created by Samer Kanbar on 12/3/26.
//

import Foundation
import PDFKit
import UIKit

enum DOTOfficialPDFService {
    static let officialURL = URL(
        string: "https://www.transportation.gov/sites/dot.gov/files/2024-09/Service%20Animal%20-%20Air%20Transportation%20Form%20FINAL%209.20.24.pdf"
    )!

    private static var cachedTemplateURL: URL {
        let supportDir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        try? FileManager.default.createDirectory(at: supportDir, withIntermediateDirectories: true)
        return supportDir.appendingPathComponent("DOT_Service_Animal_Form_2105-0576.pdf")
    }

    static func loadOfficialTemplateDocument() async -> PDFDocument? {
        if let bundleURL = Bundle.main.url(forResource: "DOT_Service_Animal_Form", withExtension: "pdf"),
           let doc = PDFDocument(url: bundleURL) {
            return doc
        }

        if FileManager.default.fileExists(atPath: cachedTemplateURL.path),
           let doc = PDFDocument(url: cachedTemplateURL) {
            return doc
        }

        do {
            let (data, _) = try await URLSession.shared.data(from: officialURL)
            if let doc = PDFDocument(data: data), doc.pageCount >= 1 {
                try? data.write(to: cachedTemplateURL, options: .atomic)
                return doc
            }
        } catch {
            return nil
        }
        return nil
    }

    @MainActor
    static func generateFilledOfficialPDF(
        payload: DOTFormPayload,
        signatureImage: UIImage?
    ) async -> Data {
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "MM/dd/yyyy"
        let rabiesDateStr = dateFormatter.string(from: payload.rabiesExpirationDate)
        let signedDateStr = dateFormatter.string(from: payload.signatureDate)

        let effectiveBehaviorOrg = payload.sameAsTaskTrainer ? payload.taskTrainerOrOrg : payload.behaviorTrainerOrOrg
        let effectiveBehaviorPhone = payload.sameAsTaskTrainer ? payload.taskTrainerPhone : payload.behaviorTrainerPhone

        if let templateDoc = await loadOfficialTemplateDocument(),
           let page0 = templateDoc.page(at: 0) {
            let pageLayout = populateAcroFormAnnotations(
                on: page0,
                payload: payload,
                rabiesDateStr: rabiesDateStr,
                signedDateStr: signedDateStr,
                effectiveBehaviorOrg: effectiveBehaviorOrg,
                effectiveBehaviorPhone: effectiveBehaviorPhone
            )
            return flattenAllPages(
                of: templateDoc,
                page1Layout: pageLayout,
                signatureImage: signatureImage
            )
        }

        return renderEmergencyOfflineFallback(
            payload: payload,
            rabiesDateStr: rabiesDateStr,
            signedDateStr: signedDateStr,
            effectiveBehaviorOrg: effectiveBehaviorOrg,
            effectiveBehaviorPhone: effectiveBehaviorPhone,
            signatureImage: signatureImage
        )
    }

    private struct CheckboxRenderEntry {
        let pdfBounds: CGRect
        let isChecked: Bool
    }

    private struct Page1RenderLayout {
        let checkboxes: [CheckboxRenderEntry]
        let signaturePDFBounds: CGRect?
    }

    /// Splits text cleanly across a shorter Line 1 and full-width Line 2 at word boundaries.
    private static func splitIntoTwoLines(_ text: String, firstLineMaxChars: Int) -> (String, String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count > firstLineMaxChars else {
            return (trimmed, "")
        }
        let prefix = String(trimmed.prefix(firstLineMaxChars))
        if let lastSpace = prefix.lastIndex(of: " ") {
            let line1 = String(trimmed[..<lastSpace]).trimmingCharacters(in: .whitespaces)
            let line2 = String(trimmed[lastSpace...]).trimmingCharacters(in: .whitespaces)
            return (line1, line2)
        }
        let splitIdx = trimmed.index(trimmed.startIndex, offsetBy: firstLineMaxChars)
        return (String(trimmed[..<splitIdx]), String(trimmed[splitIdx...]))
    }

    /// Populates all form text fields, checkboxes, and bottom Signature/Date widgets on Page 1.
    private static func populateAcroFormAnnotations(
        on page: PDFPage,
        payload: DOTFormPayload,
        rabiesDateStr: String,
        signedDateStr: String,
        effectiveBehaviorOrg: String,
        effectiveBehaviorPhone: String
    ) -> Page1RenderLayout {
        let annotations = page.annotations

        let allTextWidgets = annotations.filter { $0.widgetFieldType == .text }

        // Separate upper form fields (Sections A–D, midY >= 140) from the bottom Signature & Date row (midY < 140)
        let upperTextWidgets = allTextWidgets
            .filter { $0.bounds.midY >= 140 }
            .sorted {
                if abs($0.bounds.midY - $1.bounds.midY) > 6 {
                    return $0.bounds.midY > $1.bounds.midY
                }
                return $0.bounds.minX < $1.bounds.minX
            }

        let bottomTextWidgets = allTextWidgets
            .filter { $0.bounds.midY < 140 }
            .sorted { $0.bounds.minX < $1.bounds.minX }

        let buttonWidgets = annotations
            .filter { $0.widgetFieldType == .button }
            .sorted { $0.bounds.midY > $1.bounds.midY }

        let (descLine1, descLine2) = splitIntoTwoLines(payload.animalDescription, firstLineMaxChars: 38)
        let rawExplanation = payload.attestNoAggressiveBehavior ? "" : payload.aggressiveBehaviorExplanation
        let (explainLine1, explainLine2) = splitIntoTwoLines(rawExplanation, firstLineMaxChars: 42)

        // Exact 15 upper text widgets on Page 1 in top-to-bottom, left-to-right order:
        //  0: Service Animal Handler's full Name
        //  1: Handler Phone
        //  2: Handler Email
        //  3: Animal's Name
        //  4: Animal's Description (including weight and color) - Line 1
        //  5: Animal's Description - Line 2
        //  6: Date vaccination expires in the animal (mm/dd/yyyy)
        //  7: Veterinarian's Name (signature not required)
        //  8: Veterinarian's Phone
        //  9: Name of Task Trainer or Training Organization
        // 10: Task Trainer Phone
        // 11: Name of Behavior Trainer or Training Organization
        // 12: Behavior Trainer Phone
        // 13: If you are unable to make this attestation, please explain why - Line 1
        // 14: Explain why - Line 2
        let upperValues: [String] = [
            payload.handlerFullName,
            payload.handlerPhone,
            payload.handlerEmail,
            payload.animalName,
            descLine1,
            descLine2,
            rabiesDateStr,
            payload.veterinarianName,
            payload.veterinarianPhone,
            payload.taskTrainerOrOrg,
            payload.taskTrainerPhone,
            effectiveBehaviorOrg,
            effectiveBehaviorPhone,
            explainLine1,
            explainLine2
        ]

        for (index, widget) in upperTextWidgets.enumerated() where index < upperValues.count {
            widget.widgetStringValue = upperValues[index]
        }

        // Bottom row: Left widget is Handler's Signature line; Right widget is Date (mm/dd/yyyy)
        var detectedSignatureBounds: CGRect?
        if bottomTextWidgets.count >= 2 {
            // Keep signature text field empty so only the drawn signature image appears on it
            bottomTextWidgets[0].widgetStringValue = ""
            detectedSignatureBounds = bottomTextWidgets[0].bounds

            // Place Date Signed on the right-hand Date line
            bottomTextWidgets[1].widgetStringValue = signedDateStr
        } else if let dateOnlyWidget = bottomTextWidgets.first {
            dateOnlyWidget.widgetStringValue = signedDateStr
        }

        // Exact 7 checkboxes on Page 1 in top-to-bottom order
        let checkboxStates: [Bool] = [
            payload.attestDisabilityRequired,
            payload.attestHealthAndRabies,
            payload.attestTaskTrained,
            payload.attestBehaviorTrained,
            payload.understandControlRules,
            payload.attestNoAggressiveBehavior,
            payload.attestOtherAssurances
        ]

        var renderEntries: [CheckboxRenderEntry] = []
        for (index, button) in buttonWidgets.enumerated() where index < checkboxStates.count {
            let checked = checkboxStates[index]
            button.buttonWidgetState = checked ? .onState : .offState
            renderEntries.append(CheckboxRenderEntry(pdfBounds: button.bounds, isChecked: checked))
        }

        return Page1RenderLayout(
            checkboxes: renderEntries,
            signaturePDFBounds: detectedSignatureBounds
        )
    }

    /// Renders all 4 pages of the official PDFDocument, draws bold full checkmarks inside checked boxes,
    /// and draws the handler signature cleanly onto Page 1's Handler's Signature line.
    private static func flattenAllPages(
        of document: PDFDocument,
        page1Layout: Page1RenderLayout,
        signatureImage: UIImage?
    ) -> Data {
        let firstBounds = document.page(at: 0)?.bounds(for: .mediaBox) ?? CGRect(x: 0, y: 0, width: 612, height: 792)
        let renderer = UIGraphicsPDFRenderer(bounds: firstBounds)

        return renderer.pdfData { ctx in
            for pageIndex in 0..<document.pageCount {
                guard let page = document.page(at: pageIndex) else { continue }
                let bounds = page.bounds(for: .mediaBox)
                ctx.beginPage(withBounds: bounds, pageInfo: [:])

                let cg = ctx.cgContext
                cg.saveGState()
                cg.translateBy(x: 0, y: bounds.height)
                cg.scaleBy(x: 1.0, y: -1.0)
                page.draw(with: .mediaBox, to: cg)
                cg.restoreGState()

                if pageIndex == 0 {
                    // Render full, crisp checkmarks inside every checked checkbox on Page 1
                    for entry in page1Layout.checkboxes {
                        let uiRect = CGRect(
                            x: entry.pdfBounds.minX,
                            y: bounds.height - entry.pdfBounds.maxY,
                            width: entry.pdfBounds.width,
                            height: entry.pdfBounds.height
                        )
                        drawCheckboxMark(in: uiRect, isChecked: entry.isChecked, context: cg)
                    }

                    // Draw signature onto Page 1's "Handler's Signature:" line
                    if let signatureImage {
                        let signatureRect = resolveSignatureRect(
                            detectedBounds: page1Layout.signaturePDFBounds,
                            page: page,
                            pageBounds: bounds
                        )
                        signatureImage.draw(in: signatureRect)
                    }
                }
            }
        }
    }

    /// Draws a bold, complete vector checkmark (`✓`) inside the checkbox square.
    private static func drawCheckboxMark(in rect: CGRect, isChecked: Bool, context: CGContext) {
        let box = rect.insetBy(dx: 0.4, dy: 0.4)
        context.saveGState()

        context.setFillColor(UIColor.white.cgColor)
        context.fill(box)

        context.setStrokeColor(UIColor.black.cgColor)
        context.setLineWidth(1.0)
        context.stroke(box)

        if isChecked {
            let check = box.insetBy(dx: box.width * 0.14, dy: box.height * 0.16)
            context.setStrokeColor(UIColor.black.cgColor)
            context.setLineWidth(max(1.8, box.width * 0.21))
            context.setLineCap(.round)
            context.setLineJoin(.round)

            context.beginPath()
            context.move(to: CGPoint(x: check.minX, y: check.midY + check.height * 0.04))
            context.addLine(to: CGPoint(x: check.minX + check.width * 0.37, y: check.maxY))
            context.addLine(to: CGPoint(x: check.maxX, y: check.minY))
            context.strokePath()
        }

        context.restoreGState()
    }

    private static func resolveSignatureRect(
        detectedBounds: CGRect?,
        page: PDFPage,
        pageBounds: CGRect
    ) -> CGRect {
        if let b = detectedBounds {
            return CGRect(
                x: b.minX,
                y: pageBounds.height - b.maxY - 4,
                width: max(b.width, 190),
                height: max(b.height + 6, 28)
            )
        }
        if let sigWidget = page.annotations.first(where: {
            let name = ($0.fieldName ?? "").lowercased()
            return name.contains("signature") || $0.widgetFieldType == .signature
        }) {
            let b = sigWidget.bounds
            return CGRect(
                x: b.minX,
                y: pageBounds.height - b.maxY - 4,
                width: max(b.width, 190),
                height: max(b.height + 6, 28)
            )
        }
        return CGRect(x: 118, y: 692, width: 220, height: 28)
    }

    private static func renderEmergencyOfflineFallback(
        payload: DOTFormPayload,
        rabiesDateStr: String,
        signedDateStr: String,
        effectiveBehaviorOrg: String,
        effectiveBehaviorPhone: String,
        signatureImage: UIImage?
    ) -> Data {
        let pageRect = CGRect(x: 0, y: 0, width: 612, height: 792)
        return UIGraphicsPDFRenderer(bounds: pageRect).pdfData { ctx in
            ctx.beginPage()
            let titleAttrs: [NSAttributedString.Key: Any] = [.font: UIFont.boldSystemFont(ofSize: 15)]
            let bodyAttrs: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 10)]

            "OMB Control Number: 2105-0576 | Expiration Date: 09/30/2027".draw(in: CGRect(x: 42, y: 30, width: 528, height: 16), withAttributes: bodyAttrs)
            "U.S. Department of Transportation Service Animal Air Transportation Form".draw(in: CGRect(x: 42, y: 50, width: 528, height: 22), withAttributes: titleAttrs)

            let summary = """
            A. Handler: \(payload.handlerFullName) | Phone: \(payload.handlerPhone) | Email: \(payload.handlerEmail)
            B. Animal: \(payload.animalName) (\(payload.animalDescription)) | Rabies Exp: \(rabiesDateStr) | Vet: \(payload.veterinarianName) (\(payload.veterinarianPhone))
            C. Task Training: \(payload.taskTrainerOrOrg) (\(payload.taskTrainerPhone))
            D. Behavior Training: \(effectiveBehaviorOrg) (\(effectiveBehaviorPhone))
            E. Date Signed: \(signedDateStr)
            """
            summary.draw(in: CGRect(x: 42, y: 90, width: 528, height: 420), withAttributes: bodyAttrs)
            if let signatureImage {
                signatureImage.draw(in: CGRect(x: 42, y: 540, width: 240, height: 60))
            }
        }
    }
}
