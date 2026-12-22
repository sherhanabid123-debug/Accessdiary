import AccessDiaryCore
import Foundation
import Testing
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
}
