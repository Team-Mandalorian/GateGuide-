//
//  TravelDocument.swift
//  GateGuide
//
//  Created by Samer Kanbar on 12/3/26.
//

import Foundation
import SwiftData
import UniformTypeIdentifiers
import UIKit

@Model
final class TravelDocument {
    var id: UUID
    var title: String
    var fileName: String
    var utTypeIdentifier: String
    var createdAt: Date

    /// Stored outside the SQLite database file so large PDFs and scans stay fast.
    @Attribute(.externalStorage) var fileData: Data

    init(
        id: UUID = UUID(),
        title: String,
        fileName: String,
        utTypeIdentifier: String,
        createdAt: Date = .now,
        fileData: Data
    ) {
        self.id = id
        self.title = title
        self.fileName = fileName
        self.utTypeIdentifier = utTypeIdentifier
        self.createdAt = createdAt
        self.fileData = fileData
    }

    var utType: UTType {
        UTType(utTypeIdentifier) ?? .data
    }

    var isPDF: Bool {
        utType.conforms(to: .pdf)
    }

    var isImage: Bool {
        utType.conforms(to: .image)
    }

    var symbolName: String {
        if isPDF { return "doc.text" }
        if isImage { return "doc.richtext" }
        return "doc"
    }

    var kindLabel: String {
        if isPDF { return "PDF" }
        if isImage { return "Image" }
        return "Document"
    }

    /// Safe filename for writing temporary QuickLook preview files.
    var sanitizedFileName: String {
        let base = fileName.isEmpty ? title : fileName
        let cleaned = base.replacingOccurrences(of: "/", with: "-")
        if !cleaned.contains(".") {
            let ext = utType.preferredFilenameExtension ?? (isPDF ? "pdf" : "jpg")
            return "\(cleaned).\(ext)"
        }
        return cleaned
    }

    /// Writes binary data to a temporary URL for QuickLook and ShareLink.
    func writeTemporaryPreviewURL() throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("GateGuidePreviews", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let targetURL = dir.appendingPathComponent("\(id.uuidString)-\(sanitizedFileName)")
        try fileData.write(to: targetURL, options: .atomic)
        return targetURL
    }
}

// MARK: - Wireframe Sample Templates & Initial Seeding

enum SampleTravelDocuments {
    struct Template: Identifiable {
        let id: String
        let displayTitle: String
        let fileName: String
        let utType: UTType
        let symbolName: String
    }

    static let availableTemplates: [Template] = [
        Template(
            id: "airline-form",
            displayTitle: "Airline form",
            fileName: "Airline form.pdf",
            utType: .pdf,
            symbolName: "doc.text"
        ),
        Template(
            id: "trip-notes",
            displayTitle: "Trip notes",
            fileName: "Trip notes.jpg",
            utType: .jpeg,
            symbolName: "doc.richtext"
        )
    ]

    /// Seeds initial sample items once if the user's document vault is empty,
    /// matching the initial state in the wireframe.
    @MainActor
    static func seedIfNeeded(in context: ModelContext, existingCount: Int) {
        let seededKey = "GateGuide.didSeedInitialDocuments"
        guard existingCount == 0, !UserDefaults.standard.bool(forKey: seededKey) else { return }
        for template in availableTemplates {
            if let doc = makeDocument(from: template) {
                context.insert(doc)
            }
        }
        try? context.save()
        UserDefaults.standard.set(true, forKey: seededKey)
    }

    static func makeDocument(from template: Template) -> TravelDocument? {
        let data: Data?
        if template.utType.conforms(to: .pdf) {
            data = renderSampleAirlinePDF()
        } else {
            data = renderSampleTripNotesJPEG()
        }
        guard let data else { return nil }
        return TravelDocument(
            title: template.displayTitle,
            fileName: template.fileName,
            utTypeIdentifier: template.utType.identifier,
            fileData: data
        )
    }

    /// Generates a real multi-section U.S. DOT Service Animal Air Transportation sample PDF.
    private static func renderSampleAirlinePDF() -> Data {
        let pageRect = CGRect(x: 0, y: 0, width: 612, height: 792) // US Letter
        let renderer = UIGraphicsPDFRenderer(bounds: pageRect)
        return renderer.pdfData { ctx in
            ctx.beginPage()
            let titleAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.boldSystemFont(ofSize: 20),
                .foregroundColor: UIColor(red: 0.059, green: 0.298, blue: 0.227, alpha: 1)
            ]
            let subtitleAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 12, weight: .semibold),
                .foregroundColor: UIColor.darkGray
            ]
            let bodyAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 13),
                .foregroundColor: UIColor.black
            ]

            "U.S. DOT Service Animal Air Transportation Form".draw(
                in: CGRect(x: 48, y: 54, width: 516, height: 32),
                withAttributes: titleAttrs
            )
            "DTW McNamara Terminal • Airline Check-In & Gate Verification Copy".draw(
                in: CGRect(x: 48, y: 88, width: 516, height: 22),
                withAttributes: subtitleAttrs
            )

            let body = """
            1. Handler & Flight Information
               • Departure Airport: Detroit Metropolitan Wayne County Airport (DTW) — Concourse A
               • Accommodation Requested: bulkhead / floor space for trained service animal

            2. Service Animal Health, Behavior & Training Attestation
               • Vaccinations: Current Rabies & Core Immunization Records Verified
               • Public Access Training: Trained to perform disability-mitigating tasks under ADA / ACAA
               • Relief Attestation: Animal will not need to relieve itself on flight or can do so safely

            3. Gate & TSA Reminder
               • Present this form at airline check-in or gate podium if requested for flight records.
            """
            body.draw(in: CGRect(x: 48, y: 132, width: 516, height: 560), withAttributes: bodyAttrs)
        }
    }

    /// Generates a real high-resolution Trip Notes JPEG image for QuickLook previewing.
    private static func renderSampleTripNotesJPEG() -> Data? {
        let size = CGSize(width: 900, height: 1200)
        let renderer = UIGraphicsImageRenderer(size: size)
        let image = renderer.image { ctx in
            UIColor(red: 0.965, green: 0.976, blue: 0.973, alpha: 1).setFill()
            ctx.fill(CGRect(origin: .zero, size: size))

            let headerRect = CGRect(x: 48, y: 56, width: 804, height: 120)
            UIColor(red: 0.863, green: 0.925, blue: 0.894, alpha: 1).setFill()
            UIBezierPath(roundedRect: headerRect, cornerRadius: 20).fill()

            let titleAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.boldSystemFont(ofSize: 34),
                .foregroundColor: UIColor(red: 0.059, green: 0.298, blue: 0.227, alpha: 1)
            ]
            "DTW Trip & Relief Area Notes".draw(
                in: CGRect(x: 80, y: 94, width: 740, height: 48),
                withAttributes: titleAttrs
            )

            let notesAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 24, weight: .regular),
                .foregroundColor: UIColor(red: 0.055, green: 0.122, blue: 0.102, alpha: 1)
            ]
            let notes = """
            • Terminal: McNamara Terminal (Concourse A, Level 2)
            • Pre-Security Relief: Outside baggage claim doors
            • Post-Security Relief: Near Gate A34 / Concourse A center
            • Step-Free Access: Main concourse elevators & level walkways
            • Emergency Contact & Vet Info: Saved offline in GateGuide
            """
            notes.draw(in: CGRect(x: 64, y: 220, width: 772, height: 860), withAttributes: notesAttrs)
        }
        return image.jpegData(compressionQuality: 0.9)
    }
}
