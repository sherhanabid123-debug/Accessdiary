import AccessDiaryCore
import Foundation
import PDFKit
import SwiftData
import Testing
import UIKit
@testable import AccessDiary

@Suite("AccessDiary App Integration Tests")
struct AccessDiaryAppTests {
    @Test("Schema contains all expected SwiftData model types")
    func schemaModelCount() {
        #expect(AccessDiarySchema.models.count == 6)
    }

    @Test("Default place selection prefers most recently updated personal place over sample places")
    @MainActor
    func defaultPlaceSelectionPrefersLatestPersonalPlace() {
        let now = Date()
        let sampleClinic = Place(
            name: "City General Outpatient Clinic",
            category: .healthcare,
            isSampleData: true,
            updatedAt: now
        )
        let olderPersonal = Place(
            name: "Alpha Pharmacy",
            category: .shopping,
            isSampleData: false,
            updatedAt: now.addingTimeInterval(-3600)
        )
        let newerPersonal = Place(
            name: "Zebra Library",
            category: .publicBuilding,
            isSampleData: false,
            updatedAt: now.addingTimeInterval(-60)
        )

        let selectionWithPersonal = RecordExperienceSheet.defaultPlaceSelection(
            from: [olderPersonal, sampleClinic, newerPersonal]
        )
        #expect(selectionWithPersonal.selectedPlaceID == newerPersonal.id)
        #expect(selectionWithPersonal.creatingNewPlace == false)

        let selectionSamplesOnly = RecordExperienceSheet.defaultPlaceSelection(
            from: [sampleClinic]
        )
        #expect(selectionSamplesOnly.creatingNewPlace == true)
        #expect(selectionSamplesOnly.selectedPlaceID == sampleClinic.id)
    }

    @Test("The next stage follows the last one and never goes backwards")
    @MainActor
    func suggestedStageMovesForward() {
        #expect(RecordExperienceSheet.suggestedStage(after: []) == .parking)
        #expect(RecordExperienceSheet.suggestedStage(after: [.entrance]) == .interior)
        #expect(RecordExperienceSheet.suggestedStage(after: [.interior, .entrance]) == .activityArea)
        #expect(RecordExperienceSheet.suggestedStage(after: [.entrance, .exit]) == .activityArea)
    }

    @Test("ImageProcessingService caps output at 1600 pixels regardless of screen scale")
    func imageProcessingRespectsPixelLimit() async throws {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        format.opaque = true
        let sourceSize = CGSize(width: 3000, height: 2000)
        let sourceImage = UIGraphicsImageRenderer(size: sourceSize, format: format).image { ctx in
            UIColor.systemBlue.setFill()
            ctx.fill(CGRect(origin: .zero, size: sourceSize))
        }
        let rawData = try #require(sourceImage.jpegData(compressionQuality: 0.9))

        let compressedData = try #require(await ImageProcessingService.compressJPEGData(from: rawData, maxDimension: 1600))
        let outputImage = try #require(UIImage(data: compressedData))
        let cgImage = try #require(outputImage.cgImage)

        #expect(cgImage.width == 1600)
        #expect(cgImage.height == 1066)
    }

    @Test("Editing a visit updates, adds, and removes records without replacing the ones kept")
    @MainActor
    func editingVisitPreservesKeptRecords() throws {
        let container = try AccessDiarySchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let place = Place(name: "Clinic")
        context.insert(place)
        let visit = Visit(place: place, title: "Lift")
        context.insert(visit)
        RecordExperienceSheet.apply([
            DraftEncounter(
                journeyStage: .entrance,
                activityAttempted: "Trying to enter lift",
                factors: [
                    DraftFactor(kind: .facilitator, domain: .humanSupport, label: "Staff assistance", supportSource: .staffAssistance, dependability: .uncertain),
                    DraftFactor(kind: .barrier, domain: .doorsHardware, label: "Added by mistake")
                ],
                photos: [DraftPhoto(imageData: Data([1, 2, 3]), caption: "Lift")]
            ),
            DraftEncounter(journeyStage: .exit, activityAttempted: "Leaving")
        ], to: visit, in: context)
        try context.save()

        let originalEncounter = try #require(visit.orderedEncounters.first)
        let originalPhotoID = try #require(originalEncounter.photos.first?.id)
        let keptFactorID = try #require(originalEncounter.facilitators.first?.id)

        var draft = DraftEncounter(existing: originalEncounter)
        draft.factors.removeAll { $0.kind == .barrier }
        draft.factors.append(DraftFactor(kind: .barrier, domain: .physicalAccess, label: "Step at lift entrance"))
        draft.photos[0].caption = "Lift doorway"
        RecordExperienceSheet.apply([draft], to: visit, in: context)
        try context.save()

        #expect(visit.encounters.map(\.id) == [originalEncounter.id])
        #expect(originalEncounter.barriers.map(\.label) == ["Step at lift entrance"])
        #expect(originalEncounter.facilitators.map(\.id) == [keptFactorID])
        #expect(originalEncounter.photos.map(\.id) == [originalPhotoID])
        #expect(originalEncounter.photos.first?.caption == "Lift doorway")
        #expect(try context.fetchCount(FetchDescriptor<Encounter>()) == 1)
        #expect(try context.fetchCount(FetchDescriptor<EnvironmentFactor>()) == 2)

        context.delete(visit)
        try context.save()
        #expect(try context.fetchCount(FetchDescriptor<Encounter>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<EnvironmentFactor>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<PhotoEvidence>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<Place>()) == 1)
    }

    @Test("A skipped question is saved as not recorded")
    @MainActor
    func skippedOutcomeIsNotAnAnswer() throws {
        let container = try AccessDiarySchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let visit = Visit(title: "Clinic")
        context.insert(visit)
        RecordExperienceSheet.apply([DraftEncounter(journeyStage: .entrance, activityAttempted: "Going in")], to: visit, in: context)
        try context.save()
        #expect(visit.encounters.first?.outcome == .notRecorded)
    }

    @Test("Stages that would be left out are named before saving")
    @MainActor
    func blankStagesAreNamed() {
        let described = DraftEncounter(journeyStage: .entrance, activityAttempted: "Going in")
        let blank = DraftEncounter(journeyStage: .exit, activityAttempted: "  ")
        #expect(RecordExperienceSheet.blankStageTitle(for: [described]) == nil)
        #expect(RecordExperienceSheet.blankStageTitle(for: [described, blank]) == "Stage 2 Has No Description")
        #expect(RecordExperienceSheet.blankStageTitle(for: [blank, described, blank]) == "Stages 1 and 3 Have No Description")
    }

    @Test("Deleting a place removes its visits but keeps its goals and other places")
    @MainActor
    func deletingPlace() throws {
        let container = try AccessDiarySchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let place = Place(name: "Clinic")
        let other = Place(name: "Library")
        context.insert(place)
        context.insert(other)
        let visit = Visit(place: place, title: "Check-up")
        context.insert(visit)
        context.insert(Visit(place: other, title: "Books"))
        RecordExperienceSheet.apply([
            DraftEncounter(
                journeyStage: .entrance,
                activityAttempted: "Going in",
                factors: [DraftFactor(kind: .barrier, domain: .physicalAccess, label: "Step")],
                photos: [DraftPhoto(imageData: Data([1]))]
            )
        ], to: visit, in: context)
        let goal = FunctionalGoal(title: "Go in alone", relatedPlace: place)
        context.insert(goal)
        try context.save()

        context.delete(place)
        try context.save()

        #expect(place.isGone)
        #expect(visit.isGone)
        #expect(!goal.isGone)
        #expect(goal.relatedPlace == nil)
        #expect(try context.fetch(FetchDescriptor<Visit>()).map(\.title) == ["Books"])
        #expect(try context.fetchCount(FetchDescriptor<Encounter>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<EnvironmentFactor>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<PhotoEvidence>()) == 0)
    }

    @Test("Several items can be ticked at once, without adding anything twice")
    @MainActor
    func choosingSeveralFactors() throws {
        let saved = DraftFactor(existingID: UUID(), kind: .facilitator, domain: .physicalAccess, label: "Step-free ramp",
                                supportSource: .fixedFeature, dependability: .variable, detail: "Wet when it rains")
        let choices = FactorSelection.choices(for: .facilitator)
        let ramp = try #require(choices.first { $0.label == "Step-free ramp" })
        let staff = try #require(choices.first { $0.label == "Staff or security assistance" })
        let chair = try #require(choices.first { $0.label == "Nearby bench or chair" })
        let nothing = DraftFactor(kind: .facilitator, domain: .physicalAccess, label: "  ")

        var selection = FactorSelection(kind: .facilitator, existing: [saved])
        #expect(selection.addedCount(adding: nothing) == 0)
        selection.toggle(staff)
        selection.toggle(chair)
        #expect(selection.addedCount(adding: nothing) == 2)
        #expect(selection.item(staff.label)?.dependability == .uncertain)
        #expect(selection.item(chair.label)?.dependability == .variable)

        selection.setDependability(.predictable, for: chair.label)
        #expect(selection.item(chair.label)?.dependability == .predictable)
        #expect(selection.item(staff.label)?.dependability == .uncertain)

        // Unticking and ticking again keeps the saved record and its note.
        selection.toggle(ramp)
        #expect(selection.item(ramp.label) == nil)
        selection.toggle(ramp)
        #expect(selection.item(ramp.label) == saved)

        let repeated = DraftFactor(kind: .facilitator, domain: .physicalAccess, label: " step-free RAMP ")
        #expect(selection.result(adding: repeated).count == 3)
        let own = DraftFactor(kind: .facilitator, domain: .humanSupport, label: " My brother ")
        #expect(selection.result(adding: own).last?.label == "My brother")
        #expect(selection.addedCount(adding: own) == 3)
    }

    @Test("Correcting an item updates the saved record")
    @MainActor
    func editingFactorUpdatesRecord() throws {
        let container = try AccessDiarySchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let visit = Visit(title: "Clinic")
        context.insert(visit)
        RecordExperienceSheet.apply([DraftEncounter(journeyStage: .entrance, activityAttempted: "Going in", factors: [
            DraftFactor(kind: .facilitator, domain: .physicalAccess, label: "Ramp", supportSource: .fixedFeature, dependability: .predictable)
        ])], to: visit, in: context)
        try context.save()
        let encounter = try #require(visit.encounters.first)
        let recordID = try #require(encounter.factors.first?.id)

        var draft = DraftEncounter(existing: encounter)
        draft.factors[0].label = "Folding ramp"
        draft.factors[0].dependability = .uncertain
        draft.factors[0].detail = "Ask at the desk"
        RecordExperienceSheet.apply([draft], to: visit, in: context)
        try context.save()

        #expect(encounter.factors.map(\.id) == [recordID])
        #expect(encounter.factors.first?.label == "Folding ramp")
        #expect(encounter.factors.first?.dependability == .uncertain)
        #expect(encounter.factors.first?.detail == "Ask at the desk")
    }

    @Test("The guided story warns about the guard, then points to the ramp")
    @MainActor
    func guidedStoryTellsTheTruth() throws {
        let story = try #require(GuidedStory.load())

        let before = try #require(story.adviceAfterFirstVisit.recommended)
        #expect(before.id == story.firstVisit.id)
        #expect(before.weakestSupport == .uncertain)

        let after = try #require(story.adviceAfterBothVisits.recommended)
        #expect(after.id == story.secondVisit.id)
        #expect(after.weakestSupport < .uncertain)
        #expect(story.entranceComparison.change == .moreDependable)

        // Everything shown must be labelled as a sample.
        #expect(before.isSample && after.isSample)
        #expect(story.firstVisit.visitedAt < story.secondVisit.visitedAt)
    }

    @Test("The delete message says what goes and what stays")
    @MainActor
    func deletionMessage() {
        #expect(PlaceDetailView.deletionMessage(visitCount: 0, goalCount: 0) == "This cannot be undone.")
        #expect(PlaceDetailView.deletionMessage(visitCount: 3, goalCount: 1)
            == "This also deletes the 3 visits recorded here, with their notes and photos. The goal linked to it is kept. This cannot be undone.")
    }

    @Test("Photos keep their shape in the PDF")
    func pdfPhotosAreNotStretched() {
        #expect(ConsultationPDFExporter.photoSize(for: CGSize(width: 1200, height: 1600)) == CGSize(width: 135, height: 180))
        #expect(ConsultationPDFExporter.photoSize(for: CGSize(width: 1600, height: 1200)) == CGSize(width: 220, height: 165))
    }

    @Test("A very long note reaches the PDF in full")
    @MainActor
    func longNotesAreNotCutOff() async throws {
        let container = try AccessDiarySchema.makeContainer(inMemory: true)
        let place = Place(name: "Library")
        let visit = Visit(place: place, title: "Long visit")
        container.mainContext.insert(place)
        container.mainContext.insert(visit)
        let note = String(repeating: "The corridor was long and busy. ", count: 400) + "Lastword"
        visit.encounters.append(Encounter(activityAttempted: "Reach the desk", notes: note))
        let empty = Place(name: "Museum")
        container.mainContext.insert(empty)

        let report = ConsultationSummaryFormatter.buildReport(places: [place, empty], goals: [], includePhotos: false)
        let url = try await ConsultationPDFExporter.exportPDF(from: report)
        defer { try? FileManager.default.removeItem(at: url) }
        let text = try #require(PDFDocument(url: url)?.string)
        #expect(text.contains("Lastword"))
        #expect(text.contains("No visits recorded yet."))
    }

    @Test("Erasing removes saved PDFs and nothing else")
    func erasingRemovesSavedPDFs() throws {
        let folder = FileManager.default.temporaryDirectory
        let summary = folder.appendingPathComponent("AccessDiary-Summary-1.pdf")
        let other = folder.appendingPathComponent("Something Else.pdf")
        try Data("a".utf8).write(to: summary)
        try Data("b".utf8).write(to: other)
        defer { try? FileManager.default.removeItem(at: other) }

        try ConsultationPDFExporter.deleteSavedPDFs()

        #expect(!FileManager.default.fileExists(atPath: summary.path))
        #expect(FileManager.default.fileExists(atPath: other.path))
    }

    @Test("Text fields keep a short spoken name")
    @MainActor
    func promptFieldSpokenName() {
        #expect(PromptField.spokenName(for: "Goal (e.g., Enter the library comfortably)") == "Goal")
        #expect(PromptField.spokenName(for: "What were you trying to do?") == "What were you trying to do?")
    }
}
