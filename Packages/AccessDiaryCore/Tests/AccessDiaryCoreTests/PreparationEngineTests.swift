import Foundation
import Testing
@testable import AccessDiaryCore

@Suite("PreparationEngine Tests")
struct PreparationEngineTests {
    @Test("Empty place returns clear guidance without warnings")
    func emptyPlaceBrief() {
        let place = Place(name: "Community Library", category: .publicBuilding)
        let brief = PreparationEngine.makeBrief(for: place)

        #expect(brief.totalVisits == 0)
        #expect(brief.lastVisitedAt == nil)
        #expect(brief.uncertainSupportWarnings.isEmpty)
        #expect(!brief.hasWarnings)
        #expect(!brief.prepChecklist.isEmpty)
    }

    @Test("Uncertain human support generates warning and verification disclaimer")
    func uncertainHumanSupportWarning() {
        let place = Place(name: "Town Hall", category: .publicBuilding)
        let visit = Visit(
            place: place,
            visitedAt: Date(),
            title: "Permit Office Visit",
            mobilityAidSummary: "KAFOs + crutch"
        )
        let encounter = Encounter(
            visit: visit,
            stageOrder: 0,
            journeyStage: .entrance,
            activityAttempted: "Climbing front entrance steps",
            activityCategory: .stairsAndSteps,
            outcome: .completedWithHumanSupport,
            futureConsideration: "Call ahead to confirm side lift key."
        )
        let barrier = EnvironmentFactor(
            encounter: encounter,
            kind: .barrier,
            domain: .physicalAccess,
            label: "3 steps without handrail"
        )
        let uncertainHelp = EnvironmentFactor(
            encounter: encounter,
            kind: .facilitator,
            domain: .humanSupport,
            label: "Security guard steadied arm",
            supportSource: .staffAssistance,
            dependability: .uncertain
        )
        encounter.factors = [barrier, uncertainHelp]
        visit.encounters = [encounter]
        place.visits = [visit]

        let brief = PreparationEngine.makeBrief(for: place)

        #expect(brief.totalVisits == 1)
        #expect(brief.hasWarnings)
        #expect(brief.uncertainSupportWarnings.count == 1)
        #expect(brief.uncertainSupportWarnings.first?.factorLabel == "Security guard steadied arm")
        #expect(brief.recurringBarriers.first?.label == "3 steps without handrail")
        #expect(brief.futureReminders.contains("Call ahead to confirm side lift key."))
        #expect(brief.verificationDisclaimer.localizedCaseInsensitiveContains("not verified"))
    }
}
