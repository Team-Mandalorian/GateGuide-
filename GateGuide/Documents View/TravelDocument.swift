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
import SwiftUI

enum DocumentCategory: String, CaseIterable, Codable, Identifiable {
    case dotForm    = "DOT Form"
    case vetRecord  = "Vet Records"
    case tripNote   = "Trip Notes"
    case uploaded   = "Files"

    var id: String { rawValue }

    var symbolName: String {
        switch self {
        case .dotForm:   return "checkmark.seal.text.page"
        case .vetRecord: return "cross.case"
        case .tripNote:  return "note.text"
        case .uploaded:  return "doc.text"
        }
    }
}

// MARK: - Editable Form & Note Payloads

struct DOTFormPayload: Codable {
    var handlerFullName: String
    var handlerPhone: String
    var handlerEmail: String
    var attestDisabilityRequired: Bool

    var animalName: String
    var animalDescription: String
    var attestHealthAndRabies: Bool
    var rabiesExpirationDate: Date
    var veterinarianName: String
    var veterinarianPhone: String

    var attestTaskTrained: Bool
    var taskTrainerOrOrg: String
    var taskTrainerPhone: String

    var attestBehaviorTrained: Bool
    var sameAsTaskTrainer: Bool
    var behaviorTrainerOrOrg: String
    var behaviorTrainerPhone: String
    var understandControlRules: Bool
    var attestNoAggressiveBehavior: Bool
    var aggressiveBehaviorExplanation: String

    var attestOtherAssurances: Bool
    var signatureDate: Date

    /// Stored as [[[Double]]] ([stroke][point][x, y]) for clean Codable persistence
    var signatureStrokePoints: [[[Double]]]

    init(
        handlerFullName: String,
        handlerPhone: String,
        handlerEmail: String,
        attestDisabilityRequired: Bool,
        animalName: String,
        animalDescription: String,
        attestHealthAndRabies: Bool,
        rabiesExpirationDate: Date,
        veterinarianName: String,
        veterinarianPhone: String,
        attestTaskTrained: Bool,
        taskTrainerOrOrg: String,
        taskTrainerPhone: String,
        attestBehaviorTrained: Bool,
        sameAsTaskTrainer: Bool,
        behaviorTrainerOrOrg: String,
        behaviorTrainerPhone: String,
        understandControlRules: Bool,
        attestNoAggressiveBehavior: Bool,
        aggressiveBehaviorExplanation: String,
        attestOtherAssurances: Bool,
        signatureDate: Date = .now,
        signatureStrokePoints: [[[Double]]]
    ) {
        self.handlerFullName = handlerFullName
        self.handlerPhone = handlerPhone
        self.handlerEmail = handlerEmail
        self.attestDisabilityRequired = attestDisabilityRequired
        self.animalName = animalName
        self.animalDescription = animalDescription
        self.attestHealthAndRabies = attestHealthAndRabies
        self.rabiesExpirationDate = rabiesExpirationDate
        self.veterinarianName = veterinarianName
        self.veterinarianPhone = veterinarianPhone
        self.attestTaskTrained = attestTaskTrained
        self.taskTrainerOrOrg = taskTrainerOrOrg
        self.taskTrainerPhone = taskTrainerPhone
        self.attestBehaviorTrained = attestBehaviorTrained
        self.sameAsTaskTrainer = sameAsTaskTrainer
        self.behaviorTrainerOrOrg = behaviorTrainerOrOrg
        self.behaviorTrainerPhone = behaviorTrainerPhone
        self.understandControlRules = understandControlRules
        self.attestNoAggressiveBehavior = attestNoAggressiveBehavior
        self.aggressiveBehaviorExplanation = aggressiveBehaviorExplanation
        self.attestOtherAssurances = attestOtherAssurances
        self.signatureDate = signatureDate
        self.signatureStrokePoints = signatureStrokePoints
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        handlerFullName = try c.decode(String.self, forKey: .handlerFullName)
        handlerPhone = try c.decode(String.self, forKey: .handlerPhone)
        handlerEmail = try c.decode(String.self, forKey: .handlerEmail)
        attestDisabilityRequired = try c.decode(Bool.self, forKey: .attestDisabilityRequired)
        animalName = try c.decode(String.self, forKey: .animalName)
        animalDescription = try c.decode(String.self, forKey: .animalDescription)
        attestHealthAndRabies = try c.decode(Bool.self, forKey: .attestHealthAndRabies)
        rabiesExpirationDate = try c.decode(Date.self, forKey: .rabiesExpirationDate)
        veterinarianName = try c.decode(String.self, forKey: .veterinarianName)
        veterinarianPhone = try c.decode(String.self, forKey: .veterinarianPhone)
        attestTaskTrained = try c.decode(Bool.self, forKey: .attestTaskTrained)
        taskTrainerOrOrg = try c.decode(String.self, forKey: .taskTrainerOrOrg)
        taskTrainerPhone = try c.decode(String.self, forKey: .taskTrainerPhone)
        attestBehaviorTrained = try c.decode(Bool.self, forKey: .attestBehaviorTrained)
        sameAsTaskTrainer = try c.decode(Bool.self, forKey: .sameAsTaskTrainer)
        behaviorTrainerOrOrg = try c.decode(String.self, forKey: .behaviorTrainerOrOrg)
        behaviorTrainerPhone = try c.decode(String.self, forKey: .behaviorTrainerPhone)
        understandControlRules = try c.decode(Bool.self, forKey: .understandControlRules)
        attestNoAggressiveBehavior = try c.decode(Bool.self, forKey: .attestNoAggressiveBehavior)
        aggressiveBehaviorExplanation = try c.decode(String.self, forKey: .aggressiveBehaviorExplanation)
        attestOtherAssurances = try c.decode(Bool.self, forKey: .attestOtherAssurances)
        signatureDate = try c.decodeIfPresent(Date.self, forKey: .signatureDate) ?? .now
        signatureStrokePoints = try c.decode([[[Double]]].self, forKey: .signatureStrokePoints)
    }

    var cgPointStrokes: [[CGPoint]] {
        signatureStrokePoints.map { stroke in
            stroke.compactMap { pair in
                guard pair.count == 2 else { return nil }
                return CGPoint(x: pair[0], y: pair[1])
            }
        }
    }

    static func encodeStrokes(_ strokes: [[CGPoint]]) -> [[[Double]]] {
        strokes.map { stroke in
            stroke.map { [Double($0.x), Double($0.y)] }
        }
    }
}

struct TripNotePayload: Codable {
    var title: String
    var body: String
}

// MARK: - SwiftData Model

@Model
final class TravelDocument {
    var id: UUID
    var title: String
    var fileName: String
    var categoryRawValue: String
    var utTypeIdentifier: String
    var createdAt: Date
    var updatedAt: Date

    @Attribute(.externalStorage) var fileData: Data
    @Attribute(.externalStorage) var structuredPayload: Data?

    init(
        id: UUID = UUID(),
        title: String,
        fileName: String,
        category: DocumentCategory = .uploaded,
        utTypeIdentifier: String,
        createdAt: Date = .now,
        updatedAt: Date = .now,
        fileData: Data,
        structuredPayload: Data? = nil
    ) {
        self.id = id
        self.title = title
        self.fileName = fileName
        self.categoryRawValue = category.rawValue
        self.utTypeIdentifier = utTypeIdentifier
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.fileData = fileData
        self.structuredPayload = structuredPayload
    }

    var category: DocumentCategory {
        get { DocumentCategory(rawValue: categoryRawValue) ?? .uploaded }
        set { categoryRawValue = newValue.rawValue }
    }

    var isEditable: Bool {
        structuredPayload != nil && (category == .dotForm || category == .tripNote)
    }

    var utType: UTType {
        UTType(utTypeIdentifier) ?? .data
    }

    var isPDF: Bool {
        utType.conforms(to: .pdf)
    }

    var symbolName: String {
        category.symbolName
    }

    var sanitizedFileName: String {
        let base = fileName.isEmpty ? title : fileName
        let cleaned = base.replacingOccurrences(of: "/", with: "-")
        if !cleaned.contains(".") {
            let ext = utType.preferredFilenameExtension ?? (isPDF ? "pdf" : "jpg")
            return "\(cleaned).\(ext)"
        }
        return cleaned
    }

    func writeTemporaryPreviewURL() throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("GateGuidePreviews", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let stamp = Int(updatedAt.timeIntervalSince1970)
        let targetURL = dir.appendingPathComponent("\(id.uuidString)-\(stamp)-\(sanitizedFileName)")
        try fileData.write(to: targetURL, options: .atomic)
        return targetURL
    }

    @MainActor
    func presentAirPrint() {
        guard UIPrintInteractionController.canPrint(fileData) else { return }
        let printController = UIPrintInteractionController.shared
        let printInfo = UIPrintInfo(dictionary: nil)
        printInfo.outputType = .general
        printInfo.jobName = title
        printController.printInfo = printInfo
        printController.printingItem = fileData
        printController.present(animated: true)
    }
}

struct ShareableDocumentFile: Transferable {
    let data: Data
    let fileName: String
    let contentType: UTType

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .data) { item in
            item.data
        }
        .suggestedFileName { $0.fileName }
    }
}
