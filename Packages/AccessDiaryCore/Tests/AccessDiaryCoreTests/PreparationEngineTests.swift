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
        #expect(brief.personalVisitCount == 0)
        #expect(brief.sampleVisitCount == 0)
        #expect(brief.lastVisitedAt == nil)
        #expect(brief.uncertainSupportWarnings.isEmpty)
        #expect(!brief.hasWarnings)
        #expect(!brief.prepChecklist.isEmpty)
    }

    @Test("Uncertain human support preserves activity context and avoids capture-mode phrasing")
    func uncertainHumanSupportWarningPreservesActivity() {
        let place = Place(name: "City General Outpatient Clinic", category: .healthcare)
        let visit = Visit(
            place: place,
            visitedAt: Date(),
            title: "Trying to enter lift",
            mobilityAidSummary: "KAFOs + crutch"
        )
        let encounter = Encounter(
            visit: visit,
            stageOrder: 0,
            journeyStage: .general,
            activityAttempted: "Trying to enter lift",
            activityCategory: .enteringBuilding,
            outcome: .completedWithHumanSupport,
            notes: "The lift entrance had a step, thick",
            futureConsideration: "Careful when entering"
        )
        let uncertainHelp = EnvironmentFactor(
            encounter: encounter,
            kind: .facilitator,
            domain: .humanSupport,
            label: "Staff or security assistance",
            supportSource: .staffAssistance,
            dependability: .uncertain
        )
        encounter.factors = [uncertainHelp]
        visit.encounters = [encounter]
        place.visits = [visit]

        let brief = PreparationEngine.makeBrief(for: place)

        #expect(brief.totalVisits == 1)
        #expect(brief.hasWarnings)
        #expect(brief.uncertainSupportWarnings.count == 1)
        let warning = brief.uncertainSupportWarnings[0]
        #expect(warning.factorLabel == "Staff or security assistance")
        #expect(warning.message.contains("trying to enter lift"))
        #expect(!warning.message.localizedCaseInsensitiveContains("single moment"))
        #expect(brief.recurringBarriers.isEmpty) // Free-text notes must not infer barriers
        #expect(brief.futureReminders.contains("Careful when entering"))
        #expect(brief.sourcedReminders.contains(where: { $0.text == "Careful when entering" && $0.isUserAuthored && $0.source == .personal }))
        #expect(brief.verificationDisclaimer.localizedCaseInsensitiveContains("not verified"))
    }

    @Test("Empty activity uses neutral fallback without awkward capture-mode labels")
    func emptyActivityUsesNeutralFallback() {
        let place = Place(name: "Local Pharmacy", category: .shopping)
        let visit = Visit(place: place, visitedAt: Date(), title: "Quick Stop")
        let encounter = Encounter(
            visit: visit,
            stageOrder: 0,
            journeyStage: .general,
            activityAttempted: "",
            outcome: .completedWithHumanSupport
        )
        encounter.factors = [
            EnvironmentFactor(
                encounter: encounter,
                kind: .facilitator,
                domain: .humanSupport,
                label: "Staff assistance",
                supportSource: .staffAssistance,
                dependability: .uncertain
            )
        ]
        visit.encounters = [encounter]
        place.visits = [visit]

        let brief = PreparationEngine.makeBrief(for: place)
        let msg = brief.uncertainSupportWarnings.first?.message ?? ""

        #expect(!msg.isEmpty)
        #expect(!msg.localizedCaseInsensitiveContains("single moment"))
        #expect(!msg.localizedCaseInsensitiveContains("quick log"))
        #expect(!msg.localizedCaseInsensitiveContains("unknown activity"))
    }

    @Test("Separates sample and personal observations without silently merging")
    func separatesSampleAndPersonalObservations() {
        let now = Date()
        let earlier = Calendar.current.date(byAdding: .day, value: -10, to: now)!
        let place = Place(name: "City General Outpatient Clinic", category: .healthcare, isSampleData: true)

        let sampleVisit = Visit(place: place, visitedAt: earlier, title: "Sample Visit", isSampleData: true)
        let sampleEnc = Encounter(
            visit: sampleVisit,
            stageOrder: 0,
            journeyStage: .entrance,
            activityAttempted: "Climbing 4 main entrance steps",
            outcome: .completedWithHumanSupport,
            futureConsideration: "Use East Side Ramp",
            isSampleData: true
        )
        sampleEnc.factors = [
            EnvironmentFactor(encounter: sampleEnc, kind: .barrier, domain: .physicalAccess, label: "4 steps without handrail"),
            EnvironmentFactor(encounter: sampleEnc, kind: .facilitator, domain: .humanSupport, label: "Staff or security assistance", supportSource: .staffAssistance, dependability: .uncertain)
        ]
        sampleVisit.encounters = [sampleEnc]

        let personalVisit = Visit(place: place, visitedAt: now, title: "Trying to enter lift", isSampleData: false)
        let personalEnc = Encounter(
            visit: personalVisit,
            stageOrder: 0,
            journeyStage: .general,
            activityAttempted: "Trying to enter lift",
            outcome: .completedWithHumanSupport,
            futureConsideration: "Careful when entering",
            isSampleData: false
        )
        personalEnc.factors = [
            EnvironmentFactor(encounter: personalEnc, kind: .facilitator, domain: .humanSupport, label: "Staff or security assistance", supportSource: .staffAssistance, dependability: .uncertain)
        ]
        personalVisit.encounters = [personalEnc]

        place.visits = [sampleVisit, personalVisit]

        let brief = PreparationEngine.makeBrief(for: place)

        #expect(brief.totalVisits == 2)
        #expect(brief.personalVisitCount == 1)
        #expect(brief.sampleVisitCount == 1)
        #expect(brief.hasMixedSources)
        #expect(brief.hasSampleObservations)
        #expect(brief.uncertainSupportWarnings.count == 2)
        #expect(brief.uncertainSupportWarnings[0].source == .personal)
        #expect(brief.uncertainSupportWarnings[0].message.contains("trying to enter lift"))
        #expect(brief.uncertainSupportWarnings[1].source == .sample)
        #expect(brief.uncertainSupportWarnings[1].message.contains("climbing 4 main entrance steps"))
        #expect(brief.recurringBarriers.first?.source == .sample)
        #expect(brief.sourcedReminders.contains(where: { $0.text == "Careful when entering" && $0.source == .personal }))
    }
}
