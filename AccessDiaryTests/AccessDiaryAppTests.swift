import AccessDiaryCore
import Foundation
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
}
