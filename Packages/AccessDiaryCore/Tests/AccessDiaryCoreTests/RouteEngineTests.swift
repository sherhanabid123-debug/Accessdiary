import Foundation
import SwiftData
import Testing
@testable import AccessDiaryCore

@Suite("RouteEngine Tests")
struct RouteEngineTests {
    private struct Step {
        var stage: JourneyStage
        var outcome: EncounterOutcome = .completedWithDeviceOrFeature
        var helpers: [SupportDependability] = []
        var barriers: Int = 0
    }

    private func visit(_ title: String, daysAgo: Double = 1, isSample: Bool = false, _ steps: [Step]) -> Visit {
        let visit = Visit(
            visitedAt: Date(timeIntervalSince1970: 1_800_000_000 - daysAgo * 86_400),
            title: title,
            isSampleData: isSample
        )
        visit.encounters = steps.enumerated().map { index, step in
            let encounter = Encounter(
                stageOrder: index,
                journeyStage: step.stage,
                activityAttempted: "Step \(index)",
                outcome: step.outcome,
                isSampleData: isSample
            )
            encounter.factors = step.helpers.map {
                EnvironmentFactor(kind: .facilitator, domain: .physicalAccess, label: "Helper", dependability: $0)
            } + (0..<step.barriers).map {
                EnvironmentFactor(kind: .barrier, domain: .physicalAccess, label: "Barrier \($0)")
            }
            return encounter
        }
        return visit
    }

    private func winner(_ visits: [Visit]) -> String? {
        RouteEngine.selectRoute(from: visits)?.recommended?.title
    }

    // MARK: - Choosing

    @Test("Bundled clinic story recommends the ramp visit over the visit that relied on a guard")
    @MainActor
    func sampleClinicRecommendsRamp() throws {
        let container = try AccessDiarySchema.makeContainer(inMemory: true)
        let suiteName = "RouteEngineTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        try SampleDataSeeder.seedIfEmpty(context: container.mainContext, defaults: defaults)
        let clinic = try #require(
            try container.mainContext.fetch(FetchDescriptor<Place>()).first { $0.category == .healthcare }
        )

        let selection = try #require(RouteEngine.selectRoute(for: clinic))
        let route = try #require(selection.recommended)

        #expect(route.title == "Follow-Up Appointment (East Entrance)")
        #expect(route.isSample)
        #expect(route.stages.map(\.support) == [.predictable, .predictable, .variable])
        #expect(selection.reason == "No stage was recorded as relying on help that may not be there next time.")
        #expect(selection.alternatives.map(\.weakestSupport) == [.uncertain])
    }

    @Test("A less dependable route does not win by being newer or having fewer barriers")
    func dependabilityComesFirst() {
        let relied = visit("Relied on help", daysAgo: 1, [
            Step(stage: .parking, helpers: [.predictable]),
            Step(stage: .entrance, helpers: [.uncertain])
        ])
        let ramp = visit("Ramp", daysAgo: 90, [
            Step(stage: .parking, helpers: [.predictable], barriers: 2),
            Step(stage: .entrance, helpers: [.predictable], barriers: 2)
        ])
        #expect(winner([relied, ramp]) == "Ramp")
    }

    @Test("Similar support falls back to fewer barriers, then to the more recent visit")
    func tieBreakers() {
        func route(_ title: String, daysAgo: Double, barriers: Int) -> Visit {
            visit(title, daysAgo: daysAgo, [
                Step(stage: .parking, helpers: [.predictable], barriers: barriers),
                Step(stage: .entrance, helpers: [.predictable])
            ])
        }
        #expect(winner([route("New", daysAgo: 1, barriers: 3), route("Old", daysAgo: 9, barriers: 1)]) == "Old")
        #expect(winner([route("Old", daysAgo: 9, barriers: 1), route("New", daysAgo: 1, barriers: 1)]) == "New")
    }

    // MARK: - Missing details

    @Test("Leaving out a difficult stage does not make a journey look more dependable")
    func missingStageIsNotAnAdvantage() {
        let partial = visit("Partial", daysAgo: 1, [
            Step(stage: .parking, helpers: [.predictable]),
            Step(stage: .entrance, helpers: [.predictable])
        ])
        let full = visit("Full", daysAgo: 5, [
            Step(stage: .parking, helpers: [.predictable]),
            Step(stage: .entrance, helpers: [.predictable]),
            Step(stage: .interior, helpers: [.uncertain])
        ])
        #expect(winner([partial, full]) == "Full")
    }

    @Test("A journey that never recorded the entrance ranks below one that did")
    func entranceMatters() {
        let noEntrance = visit("No entrance", [
            Step(stage: .parking, helpers: [.predictable]),
            Step(stage: .interior, helpers: [.predictable])
        ])
        let entrance = visit("Entrance", [
            Step(stage: .parking, helpers: [.predictable]),
            Step(stage: .entrance, helpers: [.uncertain])
        ])
        #expect(winner([noEntrance, entrance]) == "Entrance")
    }

    @Test("Stage support reflects the outcome when the helper was not recorded")
    func supportForStage() {
        func support(_ outcome: EncounterOutcome, _ helpers: [SupportDependability] = []) -> RouteSupport {
            let step = Step(stage: .entrance, outcome: outcome, helpers: helpers)
            return RouteEngine.support(for: visit("V", [step]).encounters[0])
        }
        #expect(support(.completedWithHumanSupport) == .uncertain)
        #expect(support(.completedWithHumanSupport, [.predictable]) == .uncertain)
        #expect(support(.completedWithDeviceOrFeature) == .notRecorded)
        #expect(support(.completedIndependently) == .independent)
        #expect(support(.completedWithDeviceOrFeature, [.predictable, .variable]) == .variable)
        #expect(support(.didNotComplete, [.predictable]) == .blocked)
    }

    @Test("A named helper keeps the dependability the user chose for them")
    func recordedHelperKeepsUserChoice() {
        let encounter = Encounter(activityAttempted: "Entering", outcome: .completedWithHumanSupport)
        encounter.factors = [EnvironmentFactor(
            kind: .facilitator,
            domain: .humanSupport,
            label: "My brother, who always comes with me",
            supportSource: .passerbyAssistance,
            dependability: .predictable
        )]
        #expect(RouteEngine.support(for: encounter) == .predictable)
    }

    // MARK: - Incomplete visits and sources

    @Test("Incomplete journeys are never recommended")
    func incompleteJourneys() throws {
        let blocked = visit("Blocked", daysAgo: 1, [
            Step(stage: .parking, helpers: [.predictable]),
            Step(stage: .entrance, outcome: .didNotComplete)
        ])
        let relied = visit("Relied on help", daysAgo: 9, [
            Step(stage: .parking, helpers: [.predictable]),
            Step(stage: .entrance, helpers: [.uncertain])
        ])
        let both = try #require(RouteEngine.selectRoute(from: [blocked, relied]))
        #expect(both.recommended?.title == "Relied on help")
        #expect(both.alternatives.map(\.title) == ["Blocked"])

        let onlyBlocked = try #require(RouteEngine.selectRoute(from: [blocked]))
        #expect(onlyBlocked.recommended == nil)
        #expect(onlyBlocked.alternatives.count == 1)
    }

    @Test("Personal journeys replace sample journeys, even when the sample looks better")
    func personalAndSampleStaySeparate() throws {
        let sample = visit("Sample", isSample: true, [
            Step(stage: .parking, helpers: [.predictable]),
            Step(stage: .entrance, helpers: [.predictable])
        ])
        let personal = visit("Mine", [
            Step(stage: .parking, helpers: [.predictable]),
            Step(stage: .entrance, helpers: [.uncertain])
        ])
        let selection = try #require(RouteEngine.selectRoute(from: [sample, personal]))
        #expect(selection.recommended?.title == "Mine")
        #expect(selection.alternatives.isEmpty)

        let blocked = visit("Mine blocked", [
            Step(stage: .parking),
            Step(stage: .entrance, outcome: .didNotComplete)
        ])
        #expect(RouteEngine.selectRoute(from: [sample, blocked])?.recommended == nil)
    }

    @Test("Places with only quick moments have no route")
    func quickMomentsHaveNoRoute() {
        #expect(RouteEngine.selectRoute(from: []) == nil)
        #expect(RouteEngine.selectRoute(from: [visit("Quick", [Step(stage: .general, helpers: [.uncertain])])]) == nil)
    }

    @Test("The same visits give the same answer in any order")
    func orderDoesNotMatter() {
        let visits = [
            visit("A", daysAgo: 1, [Step(stage: .parking, helpers: [.variable]), Step(stage: .entrance, helpers: [.uncertain])]),
            visit("B", daysAgo: 2, [Step(stage: .entrance, helpers: [.variable]), Step(stage: .interior)]),
            visit("C", daysAgo: 3, [Step(stage: .parking, helpers: [.predictable]), Step(stage: .entrance, helpers: [.variable])])
        ]
        let expected = RouteEngine.selectRoute(from: visits)
        #expect(expected != nil)
        #expect(RouteEngine.selectRoute(from: visits.reversed()) == expected)
        #expect(RouteEngine.selectRoute(from: [visits[1], visits[2], visits[0]]) == expected)
    }

    // MARK: - Gaps in the record

    @Test("An unnamed helper is still reported when something else was recorded")
    func unnamedHelperIsAGap() throws {
        let journey = visit("Ramp and a stranger", [
            Step(stage: .parking, outcome: .completedIndependently),
            Step(stage: .entrance, outcome: .completedWithHumanSupport, helpers: [.predictable]),
            Step(stage: .interior),
            Step(stage: .exit, helpers: [.predictable])
        ])
        let route = try #require(RouteEngine.selectRoute(from: [journey])?.recommended)

        #expect(route.stages.map(\.gap) == [nil, .person, .everything, nil])
        #expect(route.stages[1].support == .uncertain)
    }

    @Test("A named helper is not a gap, and neither is a stage that couldn't be completed")
    func completeRecordsHaveNoGap() {
        let helped = Encounter(activityAttempted: "Enter", outcome: .completedWithHumanSupport)
        helped.factors = [
            EnvironmentFactor(kind: .facilitator, domain: .humanSupport, label: "Guard", dependability: .uncertain)
        ]
        let blocked = Encounter(activityAttempted: "Enter", outcome: .didNotComplete)

        #expect(RouteEngine.supportGap(for: helped) == nil)
        #expect(RouteEngine.supportGap(for: blocked) == nil)
    }

    @Test("Not saying how it went is never treated as success")
    func unrecordedOutcomeIsUnknown() throws {
        let unknown = visit("Unknown", daysAgo: 1, [
            Step(stage: .parking, helpers: [.predictable]),
            Step(stage: .entrance, outcome: .notRecorded, helpers: [.predictable])
        ])
        let stage = try #require(unknown.orderedEncounters.last)
        #expect(RouteEngine.support(for: stage) == .notRecorded)
        #expect(RouteEngine.supportGap(for: stage) == .outcome)

        // Even a visit that relied on uncertain help is known to have worked once.
        let relied = visit("Relied", daysAgo: 9, [
            Step(stage: .parking, helpers: [.predictable]),
            Step(stage: .entrance, helpers: [.uncertain])
        ])
        #expect(winner([unknown, relied]) == "Relied")

        let blocked = visit("Blocked", [
            Step(stage: .parking),
            Step(stage: .entrance, outcome: .didNotComplete)
        ])
        #expect(RouteEngine.selectRoute(from: [unknown])?.reason == "This is the only journey recorded here.")
        #expect(RouteEngine.selectRoute(from: [unknown, blocked])?.reason
            == "Every other journey recorded here had a stage that could not be completed.")
    }

    @Test("Leaving out a stage whose outcome is unknown elsewhere is not an advantage")
    func missingStageKeepsUnknownOutcome() {
        let short = visit("Short", daysAgo: 1, [
            Step(stage: .parking, helpers: [.predictable]),
            Step(stage: .entrance, helpers: [.predictable])
        ])
        let full = visit("Full", daysAgo: 9, [
            Step(stage: .parking, helpers: [.predictable]),
            Step(stage: .entrance, helpers: [.predictable]),
            Step(stage: .interior, outcome: .notRecorded)
        ])
        #expect(winner([short, full]) == "Full")
    }

    @Test("Text this version doesn't recognise is read as unknown")
    func unknownSavedOutcome() {
        let encounter = Encounter(activityAttempted: "Going in")
        encounter.outcomeRaw = "somethingNewer"
        #expect(encounter.outcome == .notRecorded)
    }
}
