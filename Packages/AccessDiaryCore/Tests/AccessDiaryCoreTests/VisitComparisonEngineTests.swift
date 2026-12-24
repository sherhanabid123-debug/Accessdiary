import Foundation
import Testing
@testable import AccessDiaryCore

@Suite("VisitComparisonEngine Tests")
struct VisitComparisonEngineTests {
    @Test("Compares visits in chronological order and preserves context differences")
    func chronologicalComparisonAndContextPreservation() {
        let now = Date()
        let earlierDate = Calendar.current.date(byAdding: .day, value: -14, to: now)!

        let place = Place(name: "Metro Clinic", category: .healthcare)

        let visitLater = Visit(
            place: place,
            visitedAt: now,
            title: "Second Visit",
            contextNote: "Dry morning",
            mobilityAidSummary: "KAFOs + forearm crutch",
            energyContext: .rested
        )
        let encLater = Encounter(
            visit: visitLater,
            stageOrder: 0,
            journeyStage: .entrance,
            activityAttempted: "Entering clinic",
            outcome: .adaptedAlternative
        )
        encLater.factors = [
            EnvironmentFactor(
                encounter: encLater,
                kind: .facilitator,
                domain: .physicalAccess,
                label: "East ramp",
                supportSource: .fixedFeature,
                dependability: .predictable
            )
        ]
        visitLater.encounters = [encLater]

        let visitEarlier = Visit(
            place: place,
            visitedAt: earlierDate,
            title: "First Visit",
            contextNote: "Rainy afternoon",
            mobilityAidSummary: "KAFOs only",
            energyContext: .highFatigue
        )
        let encEarlier = Encounter(
            visit: visitEarlier,
            stageOrder: 0,
            journeyStage: .entrance,
            activityAttempted: "Entering clinic",
            outcome: .completedWithHumanSupport
        )
        encEarlier.factors = [
            EnvironmentFactor(
                encounter: encEarlier,
                kind: .facilitator,
                domain: .humanSupport,
                label: "Staff assistance",
                supportSource: .staffAssistance,
                dependability: .uncertain
            )
        ]
        visitEarlier.encounters = [encEarlier]

        // Intentionally pass later visit first to verify ordering
        let comparison = VisitComparisonEngine.compare(visitLater, visitEarlier)

        #expect(comparison.earlier.title == "First Visit")
        #expect(comparison.later.title == "Second Visit")
        #expect(comparison.interpretationNote.contains("Equipment and energy also differed."))
        #expect(comparison.stages.map(\.change) == [.moreDependable])
        #expect(comparison.stages.first?.earlier.map(\.outcome) == [.completedWithHumanSupport])
        #expect(comparison.stages.first?.later.map(\.outcome) == [.adaptedAlternative])
        #expect(comparison.headline == "More dependable support on the later visit: Entrance.")
        #expect(comparison.interpretationNote.localizedCaseInsensitiveContains("not physical capacity alone"))
    }

    // MARK: - Stage by stage

    private func encounter(
        _ stage: JourneyStage,
        _ outcome: EncounterOutcome = .completedWithDeviceOrFeature,
        helper: SupportDependability? = nil,
        category: ActivityCategory = .other
    ) -> Encounter {
        let encounter = Encounter(
            journeyStage: stage, activityAttempted: "Try", activityCategory: category, outcome: outcome
        )
        if let helper {
            encounter.factors = [
                EnvironmentFactor(kind: .facilitator, domain: .physicalAccess, label: "Helper", dependability: helper)
            ]
        }
        return encounter
    }

    private func compare(_ earlier: [Encounter], _ later: [Encounter]) -> VisitComparison {
        func visit(_ encounters: [Encounter], at time: TimeInterval) -> Visit {
            let visit = Visit(visitedAt: Date(timeIntervalSince1970: time), title: "Visit")
            for (index, encounter) in encounters.enumerated() { encounter.stageOrder = index }
            visit.encounters = encounters
            return visit
        }
        return VisitComparisonEngine.compare(visit(earlier, at: 0), visit(later, at: 86_400))
    }

    @Test("Each kind of change is recognised")
    func changes() {
        func change(_ a: Encounter, _ b: Encounter) -> StageChange? { compare([a], [b]).stages.first?.change }

        #expect(change(encounter(.exit, helper: .predictable), encounter(.exit, helper: .variable)) == .lessDependable)
        #expect(change(encounter(.exit, helper: .predictable), encounter(.exit, helper: .predictable)) == .sameRecord)
        #expect(change(encounter(.exit, .didNotComplete), encounter(.exit)) == .completedOnlyLater)
        #expect(change(encounter(.exit), encounter(.exit, .didNotComplete)) == .completedOnlyEarlier)
        #expect(change(encounter(.exit, .didNotComplete), encounter(.exit, .didNotComplete)) == .completedOnNeither)
    }

    @Test("Doing something independently isn't ranked above using a ramp")
    func independenceIsNotAScore() {
        let result = compare([encounter(.entrance, helper: .predictable)], [encounter(.entrance, .completedIndependently)])
        #expect(result.stages.first?.change == .similarSupport)
    }

    @Test("Missing details are never read as better or worse")
    func missingDetailsAreUnknown() {
        let result = compare([encounter(.entrance, helper: .uncertain)], [encounter(.entrance)])
        #expect(result.stages.first?.change == .notEnoughRecorded)
        #expect(result.headline == "Not enough recorded to compare: Entrance.")

        let noStageInCommon = compare([encounter(.parking)], [encounter(.exit)])
        #expect(noStageInCommon.stages.map(\.change) == [.earlierOnly, .laterOnly])
        #expect(noStageInCommon.headline.contains("don't share a stage"))
    }

    @Test("Not saying how it went isn't compared as completed")
    func unrecordedOutcomeIsNotCompleted() {
        func change(_ a: Encounter, _ b: Encounter) -> StageChange? { compare([a], [b]).stages.first?.change }
        let unknown = encounter(.exit, .notRecorded, helper: .uncertain)

        #expect(change(encounter(.exit, .didNotComplete), unknown) == .notEnoughRecorded)
        #expect(change(unknown, encounter(.exit, helper: .predictable)) == .notEnoughRecorded)
        #expect(change(unknown, encounter(.exit, .didNotComplete)) == .completedOnlyEarlier)
    }

    @Test("A second attempt at the same stage isn't hidden by the first")
    func repeatedStageKeepsEveryRecord() {
        let result = compare(
            [encounter(.entrance, helper: .predictable)],
            [encounter(.entrance, helper: .predictable), encounter(.entrance, .didNotComplete)]
        )
        #expect(result.stages.first?.later.count == 2)
        #expect(result.stages.first?.change == .completedOnlyEarlier)
    }

    @Test("Single moments are only compared when the activity matches")
    func singleMoments() {
        let door = encounter(.general, helper: .uncertain, category: .doorsAndHardware)
        let seat = encounter(.general, helper: .predictable, category: .seatingAndRest)
        let laterDoor = encounter(.general, helper: .predictable, category: .doorsAndHardware)

        #expect(compare([door], [seat]).stages.first?.change == .differentActivities)
        #expect(compare([door], [laterDoor]).stages.first?.change == .moreDependable)
    }
}
