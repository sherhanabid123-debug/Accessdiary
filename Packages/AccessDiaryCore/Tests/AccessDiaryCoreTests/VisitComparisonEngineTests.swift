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
        #expect(comparison.contextChanges.contains(where: { $0.contains("KAFOs only") && $0.contains("KAFOs + forearm crutch") }))
        #expect(comparison.contextChanges.contains(where: { $0.contains("High Fatigue") && $0.contains("Well Rested") }))
        #expect(comparison.stageComparisons.count == 1)
        #expect(comparison.stageComparisons.first?.earlierOutcome == .completedWithHumanSupport)
        #expect(comparison.stageComparisons.first?.laterOutcome == .adaptedAlternative)
        #expect(comparison.interpretationNote.localizedCaseInsensitiveContains("not physical capacity alone"))
    }
}
