import Foundation
import Testing
@testable import AccessDiaryCore

@Suite("InsightsEngine Tests")
struct InsightsEngineTests {
    @Test("Aggregates recurring facilitators, barriers, and qualifies small sample sizes")
    func aggregatesPatternsTransparently() {
        let visit1 = Visit(title: "V1")
        let e1 = Encounter(visit: visit1, activityAttempted: "Stairs", outcome: .completedWithDeviceOrFeature)
        e1.factors = [
            EnvironmentFactor(encounter: e1, kind: .facilitator, domain: .physicalAccess, label: "Continuous handrail", supportSource: .fixedFeature, dependability: .predictable),
            EnvironmentFactor(encounter: e1, kind: .barrier, domain: .physicalAccess, label: "Steep steps")
        ]
        visit1.encounters = [e1]

        let visit2 = Visit(title: "V2")
        let e2 = Encounter(visit: visit2, activityAttempted: "Entry", outcome: .completedWithHumanSupport)
        e2.factors = [
            EnvironmentFactor(encounter: e2, kind: .facilitator, domain: .physicalAccess, label: "Continuous handrail", supportSource: .fixedFeature, dependability: .predictable),
            EnvironmentFactor(encounter: e2, kind: .facilitator, domain: .humanSupport, label: "Guard helped", supportSource: .staffAssistance, dependability: .uncertain),
            EnvironmentFactor(encounter: e2, kind: .barrier, domain: .physicalAccess, label: "No ramp at front")
        ]
        visit2.encounters = [e2]

        let report = InsightsEngine.analyze(visits: [visit1, visit2])

        #expect(report.totalVisits == 2)
        #expect(report.totalEncounters == 2)
        #expect(report.topFacilitators.first?.label == "Continuous handrail")
        #expect(report.topFacilitators.first?.count == 2)
        #expect(report.insights.contains(where: { $0.title.contains("Continuous handrail") }))
        #expect(report.insights.contains(where: { $0.title.contains("human support") }))
        #expect(report.confidenceNote.localizedCaseInsensitiveContains("Limited history"))
    }
}
