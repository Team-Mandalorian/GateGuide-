//
//  DOTFormBuilderView.swift
//  GateGuide
//
//  Created by Samer Kanbar on 12/3/26.
//

import SwiftUI
import SwiftData
import UniformTypeIdentifiers
import UIKit

struct DOTFormBuilderView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var dogProfiles: [ServiceDogProfile]

    let existingDocument: TravelDocument?
    let onDocumentSaved: (TravelDocument) -> Void

    // Section A: Service Animal Handler Information
    @State private var handlerFullName = ""
    @State private var handlerPhone = ""
    @State private var handlerEmail = ""
    @State private var attestDisabilityRequired = true

    // Section B: Service Animal Identification & Health Information
    @State private var animalName = ""
    @State private var animalDescription = ""
    @State private var attestHealthAndRabies = true
    @State private var rabiesExpirationDate = Calendar.current.date(byAdding: .year, value: 1, to: .now) ?? .now
    @State private var veterinarianName = ""
    @State private var veterinarianPhone = ""

    // Section C: Service Animal Task Training
    @State private var attestTaskTrained = true
    @State private var taskTrainerOrOrg = ""
    @State private var taskTrainerPhone = ""

    // Section D: Service Animal Behavior Training (Both toggles default to unchecked)
    @State private var sameAsTaskTrainer = false
    @State private var behaviorTrainerOrOrg = ""
    @State private var behaviorTrainerPhone = ""
    @State private var attestBehaviorTrained = true
    @State private var understandControlRules = true
    @State private var attestNoAggressiveBehavior = false
    @State private var aggressiveBehaviorExplanation = ""

    // Section E: Other Assurances & Signature
    @State private var attestOtherAssurances = true
    @State private var signatureStrokes: [[CGPoint]] = []
    @State private var signatureDate: Date = .now

    @State private var didLoadInitialValues = false
    @State private var isGeneratingPDF = false

    init(
        existingDocument: TravelDocument? = nil,
        onDocumentSaved: @escaping (TravelDocument) -> Void
    ) {
        self.existingDocument = existingDocument
        self.onDocumentSaved = onDocumentSaved
    }

    private var missingRequirements: [String] {
        var missing: [String] = []
        if handlerFullName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            missing.append("Handler Full Name")
        }
        if animalName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            missing.append("Animal Name")
        }
        if animalDescription.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            missing.append("Weight & Color")
        }
        if veterinarianName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            missing.append("Veterinarian Name")
        }
        if taskTrainerOrOrg.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            missing.append("Task Trainer / Organization")
        }
        if !sameAsTaskTrainer && behaviorTrainerOrOrg.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            missing.append("Behavior Trainer / Organization")
        }
        if !attestNoAggressiveBehavior && aggressiveBehaviorExplanation.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            missing.append("Explanation (or check aggressive-behavior attestation)")
        }
        if !attestDisabilityRequired || !attestHealthAndRabies || !attestTaskTrained || !attestBehaviorTrained || !understandControlRules || !attestOtherAssurances {
            missing.append("Required DOT Attestations")
        }
        if signatureStrokes.isEmpty {
            missing.append("Handler Signature")
        }
        return missing
    }

    private var isFormValid: Bool {
        missingRequirements.isEmpty && !isGeneratingPDF
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                GateGuideScreenHeader(
                    eyebrow: "OMB Control No. 2105-0576",
                    title: existingDocument == nil ? "U.S. DOT Service Animal Form" : "Edit U.S. DOT Form"
                )

                // Official DOT Reference Banner
                HStack(spacing: 12) {
                    Image(systemName: "building.columns.fill")
                        .font(.title3)
                        .foregroundStyle(GateGuideTheme.forestPrimary)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Official 4-Page Air Transportation Form (Exp. 09/30/2027)")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(GateGuideTheme.inkPrimary)

                        Link("View official transportation.gov PDF", destination: DOTOfficialPDFService.officialURL)
                            .font(.caption)
                            .foregroundStyle(GateGuideTheme.forestPrimary)
                    }

                    Spacer()
                }
                .padding(12)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(GateGuideTheme.mintTint)
                )

                // Section A: Handler Information
                formSectionCard(title: "A. Service Animal Handler Information") {
                    styledField("Service Animal Handler's Full Name *", text: $handlerFullName, contentType: .name)
                    styledField("Phone", text: $handlerPhone, contentType: .telephoneNumber, keyboard: .phonePad)
                    styledField("Email", text: $handlerEmail, contentType: .emailAddress, keyboard: .emailAddress)

                    Toggle(
                        "I attest that a service animal is required to accompany me, or the passenger with a disability traveling with me, in air transportation.",
                        isOn: $attestDisabilityRequired
                    )
                    .font(.footnote)
                    .tint(GateGuideTheme.forestPrimary)
                }

                // Section B: Service Animal ID & Health
                formSectionCard(title: "B. Animal Identification & Health") {
                    styledField("Animal's Name *", text: $animalName)
                    styledField("Animal's Description (including weight and color) *", text: $animalDescription)

                    DatePicker(
                        "Date vaccination expires *",
                        selection: $rabiesExpirationDate,
                        displayedComponents: .date
                    )
                    .font(.subheadline)
                    .tint(GateGuideTheme.forestPrimary)

                    styledField("Veterinarian's Name (signature not required) *", text: $veterinarianName)
                    styledField("Veterinarian's Phone", text: $veterinarianPhone, contentType: .telephoneNumber, keyboard: .phonePad)

                    Toggle(
                        "I attest that the animal does not have fleas or ticks or a disease that would endanger people or other animals, and is vaccinated for rabies.",
                        isOn: $attestHealthAndRabies
                    )
                    .font(.footnote)
                    .tint(GateGuideTheme.forestPrimary)
                }

                // Section C: Task Training
                formSectionCard(title: "C. Service Animal Task Training") {
                    styledField("Name of Task Trainer or Training Organization *", text: $taskTrainerOrOrg, contentType: .organizationName)
                    styledField("Trainer / Organization Phone", text: $taskTrainerPhone, contentType: .telephoneNumber, keyboard: .phonePad)

                    Toggle(
                        "I attest that the animal has been individually trained to perform a task to assist with a disability.",
                        isOn: $attestTaskTrained
                    )
                    .font(.footnote)
                    .tint(GateGuideTheme.forestPrimary)
                }

                // Section D: Public Behavior Training
                formSectionCard(title: "D. Service Animal Behavior Training") {
                    Toggle("Behavior trainer is same as task trainer", isOn: $sameAsTaskTrainer.animation(.snappy))
                        .font(.subheadline)
                        .tint(GateGuideTheme.forestPrimary)

                    if !sameAsTaskTrainer {
                        styledField("Name of Behavior Trainer or Training Organization *", text: $behaviorTrainerOrOrg, contentType: .organizationName)
                        styledField("Behavior Trainer Phone", text: $behaviorTrainerPhone, contentType: .telephoneNumber, keyboard: .phonePad)
                    }

                    Toggle(
                        "I attest that the animal has been trained to behave in a public setting.",
                        isOn: $attestBehaviorTrained
                    )
                    .font(.footnote)
                    .tint(GateGuideTheme.forestPrimary)

                    Toggle(
                        "I understand the animal must be under the Handler's control at all times and must not act aggressively or urinate/defecate in the gate area or aircraft.",
                        isOn: $understandControlRules
                    )
                    .font(.footnote)
                    .tint(GateGuideTheme.forestPrimary)

                    Toggle(
                        "I attest that, to the best of my knowledge, the animal has not behaved aggressively or caused serious injury to another person or animal. If you are unable to make this attestation, please explain why:",
                        isOn: $attestNoAggressiveBehavior.animation(.snappy)
                    )
                    .font(.footnote)
                    .tint(GateGuideTheme.forestPrimary)

                    if !attestNoAggressiveBehavior {
                        styledField("If unable to make this attestation, please explain why *", text: $aggressiveBehaviorExplanation)
                            .transition(.opacity.combined(with: .move(edge: .top)))
                    }
                }

                // Section E: Other Assurances
                formSectionCard(title: "E. Other Assurances") {
                    Toggle(
                        "I understand the animal must be harnessed, leashed, or tethered at all times in the airport and on the aircraft, I am liable for any damage, and false statements on this official DOT document are subject to penalties.",
                        isOn: $attestOtherAssurances
                    )
                    .font(.footnote)
                    .tint(GateGuideTheme.forestPrimary)
                }

                // Handler Signature & Auto-Captured Date
                formSectionCard(title: "Handler's Signature & Date") {
                    SignaturePadView(strokes: $signatureStrokes)

                    DatePicker(
                        "Date Signed (mm/dd/yyyy)",
                        selection: $signatureDate,
                        displayedComponents: .date
                    )
                    .font(.subheadline)
                    .tint(GateGuideTheme.forestPrimary)
                    .padding(.top, 4)
                }

                if !missingRequirements.isEmpty {
                    Text("Required to generate: \(missingRequirements.joined(separator: ", "))")
                        .font(.caption)
                        .foregroundStyle(GateGuideTheme.inkSecondary)
                }

                if isGeneratingPDF {
                    HStack(spacing: 10) {
                        ProgressView()
                        Text("Populating official 4-page U.S. DOT PDF…")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(GateGuideTheme.forestPrimary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                } else {
                    GateGuideActionButton(
                        title: existingDocument == nil ? "Sign & Generate Official 4-Page PDF" : "Update & Regenerate 4-Page PDF",
                        style: .primary,
                        systemImage: "checkmark.seal.fill"
                    ) {
                        Task {
                            await generateAndSaveFilledForm()
                        }
                    }
                    .opacity(isFormValid ? 1.0 : 0.45)
                    .disabled(!isFormValid)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 36)
        }
        .background(GateGuideTheme.canvasBackground.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            GateGuideBrandToolbar(airportCode: "DTW", showBrandLeading: false)
        }
        .onAppear {
            loadInitialDataIfNeeded()
        }
    }

    private func loadInitialDataIfNeeded() {
        guard !didLoadInitialValues else { return }
        didLoadInitialValues = true

        if let existingDocument,
           let payloadData = existingDocument.structuredPayload,
           let saved = try? JSONDecoder().decode(DOTFormPayload.self, from: payloadData) {
            handlerFullName = saved.handlerFullName
            handlerPhone = saved.handlerPhone
            handlerEmail = saved.handlerEmail
            attestDisabilityRequired = saved.attestDisabilityRequired

            animalName = saved.animalName
            animalDescription = saved.animalDescription
            attestHealthAndRabies = saved.attestHealthAndRabies
            rabiesExpirationDate = saved.rabiesExpirationDate
            veterinarianName = saved.veterinarianName
            veterinarianPhone = saved.veterinarianPhone

            attestTaskTrained = saved.attestTaskTrained
            taskTrainerOrOrg = saved.taskTrainerOrOrg
            taskTrainerPhone = saved.taskTrainerPhone

            attestBehaviorTrained = saved.attestBehaviorTrained
            sameAsTaskTrainer = saved.sameAsTaskTrainer
            behaviorTrainerOrOrg = saved.behaviorTrainerOrOrg
            behaviorTrainerPhone = saved.behaviorTrainerPhone
            understandControlRules = saved.understandControlRules
            attestNoAggressiveBehavior = saved.attestNoAggressiveBehavior
            aggressiveBehaviorExplanation = saved.aggressiveBehaviorExplanation

            attestOtherAssurances = saved.attestOtherAssurances
            signatureDate = saved.signatureDate
            signatureStrokes = saved.cgPointStrokes
            return
        }

        if let profile = dogProfiles.first {
            if animalName.isEmpty { animalName = profile.dogName }
            if taskTrainerOrOrg.isEmpty { taskTrainerOrOrg = profile.trainingOrganization }
        }
    }

    private func formSectionCard<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.headline.weight(.bold))
                .foregroundStyle(GateGuideTheme.forestPrimary)

            content()
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(GateGuideTheme.cardSurface)
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(GateGuideTheme.subtleBorder, lineWidth: 1)
                )
        )
    }

    private func styledField(
        _ placeholder: String,
        text: Binding<String>,
        contentType: UITextContentType? = nil,
        keyboard: UIKeyboardType = .default
    ) -> some View {
        TextField(placeholder, text: text)
            .font(.subheadline)
            .textContentType(contentType)
            .keyboardType(keyboard)
            .textInputAutocapitalization(keyboard == .emailAddress ? .never : .words)
            .autocorrectionDisabled(keyboard == .emailAddress)
            .padding(.horizontal, 12)
            .frame(minHeight: 44)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(GateGuideTheme.canvasBackground)
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(GateGuideTheme.subtleBorder, lineWidth: 1)
                    )
            )
    }

    @MainActor
    private func generateAndSaveFilledForm() async {
        isGeneratingPDF = true
        defer { isGeneratingPDF = false }

        let payload = DOTFormPayload(
            handlerFullName: handlerFullName.trimmingCharacters(in: .whitespacesAndNewlines),
            handlerPhone: handlerPhone.trimmingCharacters(in: .whitespacesAndNewlines),
            handlerEmail: handlerEmail.trimmingCharacters(in: .whitespacesAndNewlines),
            attestDisabilityRequired: attestDisabilityRequired,
            animalName: animalName.trimmingCharacters(in: .whitespacesAndNewlines),
            animalDescription: animalDescription.trimmingCharacters(in: .whitespacesAndNewlines),
            attestHealthAndRabies: attestHealthAndRabies,
            rabiesExpirationDate: rabiesExpirationDate,
            veterinarianName: veterinarianName.trimmingCharacters(in: .whitespacesAndNewlines),
            veterinarianPhone: veterinarianPhone.trimmingCharacters(in: .whitespacesAndNewlines),
            attestTaskTrained: attestTaskTrained,
            taskTrainerOrOrg: taskTrainerOrOrg.trimmingCharacters(in: .whitespacesAndNewlines),
            taskTrainerPhone: taskTrainerPhone.trimmingCharacters(in: .whitespacesAndNewlines),
            attestBehaviorTrained: attestBehaviorTrained,
            sameAsTaskTrainer: sameAsTaskTrainer,
            behaviorTrainerOrOrg: behaviorTrainerOrOrg.trimmingCharacters(in: .whitespacesAndNewlines),
            behaviorTrainerPhone: behaviorTrainerPhone.trimmingCharacters(in: .whitespacesAndNewlines),
            understandControlRules: understandControlRules,
            attestNoAggressiveBehavior: attestNoAggressiveBehavior,
            aggressiveBehaviorExplanation: attestNoAggressiveBehavior ? "" : aggressiveBehaviorExplanation.trimmingCharacters(in: .whitespacesAndNewlines),
            attestOtherAssurances: attestOtherAssurances,
            signatureDate: signatureDate,
            signatureStrokePoints: DOTFormPayload.encodeStrokes(signatureStrokes)
        )

        let signatureImage = SignaturePadView.renderSignatureImage(strokes: signatureStrokes)
        let pdfData = await DOTOfficialPDFService.generateFilledOfficialPDF(
            payload: payload,
            signatureImage: signatureImage
        )
        let encodedPayload = try? JSONEncoder().encode(payload)

        let cleanAnimal = payload.animalName
        let title = cleanAnimal.isEmpty ? "DOT Service Animal Form" : "DOT Form - \(cleanAnimal)"

        if let existingDocument {
            existingDocument.title = title
            existingDocument.fileName = "\(title).pdf"
            existingDocument.fileData = pdfData
            existingDocument.structuredPayload = encodedPayload
            existingDocument.updatedAt = .now
            try? modelContext.save()
            onDocumentSaved(existingDocument)
        } else {
            let doc = TravelDocument(
                title: title,
                fileName: "\(title).pdf",
                category: .dotForm,
                utTypeIdentifier: UTType.pdf.identifier,
                fileData: pdfData,
                structuredPayload: encodedPayload
            )
            modelContext.insert(doc)
            try? modelContext.save()
            onDocumentSaved(doc)
        }
    }
}
