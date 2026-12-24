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
        let text = ConsultationSummaryFormatter.renderPlainText(from: report)

        #expect(report.placeSections.count == 2)
        #expect(text.contains("CITY GENERAL OUTPATIENT CLINIC"))
        #expect(text.contains("WESTFIELD CIVIC CENTRE"))
        #expect(text.contains("Not a clinical assessment"))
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

    @Test("Exports label sample records, can leave them out, and only include goals for chosen places")
    @MainActor
    func exportRespectsSampleAndGoalChoices() throws {
        let container = try AccessDiarySchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let (defaults, suiteName) = makeEphemeralDefaults()
        defer { defaults.removePersistentDomain(forName: suiteName) }
        try SampleDataSeeder.seedIfEmpty(context: context, defaults: defaults)

        let clinic = try #require(try context.fetch(FetchDescriptor<Place>()).first { $0.category == .healthcare })
        let library = Place(name: "Library")
        context.insert(library)
        context.insert(Visit(place: clinic, title: "My clinic visit"))
        context.insert(FunctionalGoal(title: "Library goal", relatedPlace: library))
        context.insert(FunctionalGoal(title: "General goal"))
        try context.save()

        let places = try context.fetch(FetchDescriptor<Place>())
        let goals = try context.fetch(FetchDescriptor<FunctionalGoal>())

        let withSamples = ConsultationSummaryFormatter.buildReport(places: [clinic], goals: goals, includePhotos: false)
        let text = ConsultationSummaryFormatter.renderPlainText(from: withSamples)
        #expect(text.contains("[Sample] Initial Physiotherapy Review"))
        #expect(text.contains("\nMy clinic visit"))
        #expect(text.contains("bundled demonstration records"))
        #expect(!text.contains("Library goal"))
        #expect(!text.contains("Westfield"))
        #expect(text.contains("General goal"))

        let personalOnly = ConsultationSummaryFormatter.buildReport(
            places: places, goals: goals, includePhotos: false, includeSampleData: false
        )
        #expect(Set(personalOnly.placeSections.map(\.placeName)) == [clinic.name, "Library"])
        #expect(personalOnly.placeSections.flatMap(\.visits).map(\.title) == ["My clinic visit"])
        #expect(personalOnly.placeSections.allSatisfy { $0.uncertainWarnings.isEmpty })
        #expect(Set(personalOnly.goals.map(\.title)) == ["Library goal", "General goal"])
        #expect(!ConsultationSummaryFormatter.renderPlainText(from: personalOnly).contains("Sample"))
    }

    @Test("A summary never reports unanswered details as good news")
    @MainActor
    func exportKeepsUnknownsUnknown() throws {
        let container = try AccessDiarySchema.makeContainer(inMemory: true)
        let context = container.mainContext
        let place = Place(name: "Library")
        let visit = Visit(place: place, title: "First visit")
        let encounter = Encounter(activityAttempted: "Reach the desk")
        let helper = EnvironmentFactor(kind: .facilitator, domain: .physicalAccess, label: "Ramp")
        context.insert(place)
        context.insert(visit)
        visit.encounters.append(encounter)
        encounter.factors.append(helper)
        helper.dependability = nil
        try context.save()

        let report = ConsultationSummaryFormatter.buildReport(places: [place], goals: [], includePhotos: false)
        let text = ConsultationSummaryFormatter.renderPlainText(from: report)
        #expect(text.contains("Ramp [Not Recorded]"))
        #expect(!text.contains("Energy:"))
    }

    @Test("Sample visit dates match their notes whatever day the app is installed")
    @MainActor
    func sampleDatesMatchTheirNotes() throws {
        let calendar = Calendar(identifier: .gregorian)
        let start = Date(timeIntervalSince1970: 1_798_000_000)
        for offset in 0..<7 {
            let container = try AccessDiarySchema.makeContainer(inMemory: true)
            let (defaults, suiteName) = makeEphemeralDefaults()
            defer { defaults.removePersistentDomain(forName: suiteName) }
            let installDate = try #require(calendar.date(byAdding: .day, value: offset, to: start))
            try SampleDataSeeder.seedIfEmpty(context: container.mainContext, referenceDate: installDate, defaults: defaults)

            let visits = try container.mainContext.fetch(FetchDescriptor<Visit>())
            let mall = try #require(visits.first { $0.title == "Afternoon Errands Journey" })
            #expect(calendar.component(.weekday, from: mall.visitedAt) == 7)
            #expect(calendar.component(.hour, from: mall.visitedAt) == 14)
            for clinicVisit in visits where clinicVisit.place?.category == .healthcare {
                #expect((2...6).contains(calendar.component(.weekday, from: clinicVisit.visitedAt)))
            }
            #expect(visits.allSatisfy { $0.visitedAt < installDate })
        }
    }
}
