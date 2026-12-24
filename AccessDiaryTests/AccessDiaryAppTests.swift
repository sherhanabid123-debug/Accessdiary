import AccessDiaryCore
import Foundation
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
}
