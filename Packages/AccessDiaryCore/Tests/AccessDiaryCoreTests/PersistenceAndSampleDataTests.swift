import Foundation
import SwiftData
import Testing
@testable import AccessDiaryCore

@Suite("Persistence & Sample Data Tests")
struct PersistenceAndSampleDataTests {
    private func makeEphemeralDefaults() -> (defaults: UserDefaults, suiteName: String) {
        let suiteName = "AccessDiaryTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        return (defaults, suiteName)
    }

    @Test("SampleDataSeeder populates coherent story and clears cleanly without touching user records")
    @MainActor
    func sampleSeedAndSelectiveClear() throws {
        let container = try AccessDiarySchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let (defaults, suiteName) = makeEphemeralDefaults()
        defer { defaults.removePersistentDomain(forName: suiteName) }

        try SampleDataSeeder.seedIfEmpty(context: context, defaults: defaults)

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

    @Test("Clearing sample data preserves personal visits, encounters, and factors at a sample place")
    @MainActor
    func clearSampleDataPreservesPersonalVisitAtSampleClinic() throws {
        let container = try AccessDiarySchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let (defaults, suiteName) = makeEphemeralDefaults()
        defer { defaults.removePersistentDomain(forName: suiteName) }

        try SampleDataSeeder.seedIfEmpty(context: context, defaults: defaults)

        let places = try context.fetch(FetchDescriptor<Place>())
        let clinic = try #require(places.first(where: { $0.name == "City General Outpatient Clinic" }))

        let personalVisit = Visit(
            place: clinic,
            visitedAt: Date(),
            title: "Trying to enter lift",
            isSampleData: false
        )
        context.insert(personalVisit)

        let personalEncounter = Encounter(
            visit: personalVisit,
            stageOrder: 0,
            journeyStage: .general,
            activityAttempted: "Trying to enter lift",
            outcome: .completedWithHumanSupport,
            isSampleData: false
        )
        context.insert(personalEncounter)

        let personalFactor = EnvironmentFactor(
            encounter: personalEncounter,
            kind: .facilitator,
            domain: .humanSupport,
            label: "Staff or security assistance",
            supportSource: .staffAssistance,
            dependability: .uncertain
        )
        context.insert(personalFactor)
        try context.save()

        try SampleDataSeeder.clearSampleData(context: context)

        let remainingPlaces = try context.fetch(FetchDescriptor<Place>())
        let remainingVisits = try context.fetch(FetchDescriptor<Visit>())
        let remainingEncounters = try context.fetch(FetchDescriptor<Encounter>())
        let remainingFactors = try context.fetch(FetchDescriptor<EnvironmentFactor>())
        let remainingGoals = try context.fetch(FetchDescriptor<FunctionalGoal>())

        #expect(remainingPlaces.count == 1)
        #expect(remainingPlaces.first?.name == "City General Outpatient Clinic")
        #expect(remainingPlaces.first?.isSampleData == false)
        #expect(remainingVisits.count == 1)
        #expect(remainingVisits.first?.title == "Trying to enter lift")
        #expect(remainingEncounters.count == 1)
        #expect(remainingEncounters.first?.activityAttempted == "Trying to enter lift")
        #expect(remainingFactors.count == 1)
        #expect(remainingFactors.first?.label == "Staff or security assistance")
        #expect(remainingGoals.isEmpty)
    }

    @Test("ConsultationSummaryFormatter renders structured user-controlled report")
    @MainActor
    func consultationFormatterBuildsReport() throws {
        let container = try AccessDiarySchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let (defaults, suiteName) = makeEphemeralDefaults()
        defer { defaults.removePersistentDomain(forName: suiteName) }
        try SampleDataSeeder.seedIfEmpty(context: context, defaults: defaults)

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

    @Test("Samples do not return after erase, existing installs set flag without seeding, and reset still loads")
    @MainActor
    func firstLaunchOnlySeedingFlagBehavior() throws {
        // 1. Fresh launch seeds once, erase keeps store empty on next launch
        let container = try AccessDiarySchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let (defaults, suiteName) = makeEphemeralDefaults()
        defer { defaults.removePersistentDomain(forName: suiteName) }

        try SampleDataSeeder.seedIfEmpty(context: context, defaults: defaults)
        #expect(try context.fetchCount(FetchDescriptor<Place>()) == 2)

        for goal in try context.fetch(FetchDescriptor<FunctionalGoal>()) { context.delete(goal) }
        for place in try context.fetch(FetchDescriptor<Place>()) { context.delete(place) }
        for visit in try context.fetch(FetchDescriptor<Visit>()) { context.delete(visit) }
        try context.save()
        #expect(try context.fetchCount(FetchDescriptor<Place>()) == 0)

        try SampleDataSeeder.seedIfEmpty(context: context, defaults: defaults)
        #expect(try context.fetchCount(FetchDescriptor<Place>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<Visit>()) == 0)

        // Manual "Load Sample Story" still works after erase
        try SampleDataSeeder.resetSampleData(context: context, defaults: defaults)
        #expect(try context.fetchCount(FetchDescriptor<Place>()) == 2)

        // 2. Existing install with data sets flag without seeding sample records
        let existingContainer = try AccessDiarySchema.makeContainer(inMemory: true)
        let existingContext = existingContainer.mainContext
        let (existingDefaults, existingSuite) = makeEphemeralDefaults()
        defer { existingDefaults.removePersistentDomain(forName: existingSuite) }

        existingContext.insert(Place(name: "My Physio", category: .healthcare, isSampleData: false))
        try existingContext.save()

        try SampleDataSeeder.seedIfEmpty(context: existingContext, defaults: existingDefaults)
        #expect(try existingContext.fetchCount(FetchDescriptor<Place>()) == 1)

        // Deleting that single place later should still not trigger sample seeding
        for place in try existingContext.fetch(FetchDescriptor<Place>()) { existingContext.delete(place) }
        try existingContext.save()
        try SampleDataSeeder.seedIfEmpty(context: existingContext, defaults: existingDefaults)
        #expect(try existingContext.fetchCount(FetchDescriptor<Place>()) == 0)
    }
}
