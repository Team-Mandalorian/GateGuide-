//
//  ServiceDogProfile.swift
//  GateGuide
//

import Foundation
import SwiftData

/// The persisted information about the user's service dog.
@Model
final class ServiceDogProfile {
    var dogName: String
    var trainingOrganization: String

    /// Image data for the dog's ID card. Stored outside the database file since images can be large.
    @Attribute(.externalStorage) var idCardImageData: Data?

    init(dogName: String = "", trainingOrganization: String = "", idCardImageData: Data? = nil) {
        self.dogName = dogName
        self.trainingOrganization = trainingOrganization
        self.idCardImageData = idCardImageData
    }

    /// True when every field of the form has been filled in.
    var isComplete: Bool {
        !dogName.trimmingCharacters(in: .whitespaces).isEmpty
            && !trainingOrganization.trimmingCharacters(in: .whitespaces).isEmpty
            && idCardImageData != nil
    }
}
