import Foundation
import SwiftData
import Testing
@testable import AccessDiaryCore

@Suite("Persistence & Sample Data Tests")
struct PersistenceAndSampleDataTests {
    @Test("SampleDataSeeder populates coherent story and clears cleanly without touching user records")
    @MainActor
    func sampleSeedAndSelectiveClear() throws {
        let container = try AccessDiarySchema.makeContainer(inMemory: true)
        let context = container.mainContext

        try SampleDataSeeder.seedIfEmpty(context: context)

        let seededPlaces = try context.fetch(FetchDescriptor<Place>())
        let seededVisits = try context.fetch(FetchDescriptor<Visit>())
        let seededGoals = try context.fetch(FetchDescriptor<FunctionalGoal>())
        let seededPhotos = try context.fetch(FetchDescriptor<PhotoEvidence>())

        #expect(seededPlaces.count == 2)
        #expect(seededVisits.count == 3)
        #expect(seededGoals.count == 2)
        #expect(seededPhotos.count == 3)

        // Add a user-created place and visit
        let userPlace = Place(name: "Neighborhood Café", category: .dining, isSampleData: false)
        context.insert(userPlace)
        let userVisit = Visit(place: userPlace, title: "Morning Coffee", isSampleData: false)
        context.insert(userVisit)
        try context.save()

        // Clear only sample data
        try SampleDataSeeder.clearSampleData(context: context)

        let remainingPlaces = try context.fetch(FetchDescriptor<Place>())
        let remainingVisits = try context.fetch(FetchDescriptor<Visit>())
        let remainingGoals = try context.fetch(FetchDescriptor<FunctionalGoal>())

        #expect(remainingPlaces.count == 1)
        #expect(remainingPlaces.first?.name == "Neighborhood Café")
        #expect(remainingVisits.count == 1)
        #expect(remainingGoals.isEmpty)
    }

    @Test("ConsultationSummaryFormatter renders structured user-controlled report")
    @MainActor
    func consultationFormatterBuildsReport() throws {
        let container = try AccessDiarySchema.makeContainer(inMemory: true)
        let context = container.mainContext
        try SampleDataSeeder.seedIfEmpty(context: context)

        let places = try context.fetch(FetchDescriptor<Place>())
        let goals = try context.fetch(FetchDescriptor<FunctionalGoal>())

        let report = ConsultationSummaryFormatter.buildReport(
            places: places,
            goals: goals,
            includePhotos: true
        )
        let markdown = ConsultationSummaryFormatter.renderMarkdownText(from: report)

        #expect(report.placeSections.count == 2)
        #expect(markdown.contains("City General Outpatient Clinic"))
        #expect(markdown.contains("Westfield Civic Centre"))
        #expect(markdown.contains("Not a clinical assessment"))
    }
}
