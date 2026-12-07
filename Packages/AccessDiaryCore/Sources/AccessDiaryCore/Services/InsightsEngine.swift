import Foundation

public struct FactorFrequency: Identifiable, Sendable, Equatable {
    public let id: String
    public let label: String
    public let kind: FactorKind
    public let domain: ICFEnvironmentDomain
    public let count: Int
}

public struct DependabilityCount: Identifiable, Sendable, Equatable {
    public let id: String
    public let dependability: SupportDependability
    public let count: Int
}

public struct InsightItem: Identifiable, Sendable, Equatable {
    public let id: String
    public let title: String
    public let explanation: String
    public let evidenceCount: Int
    public let symbolName: String
    public let kind: FactorKind?
}

public struct InsightsReport: Sendable, Equatable {
    public let totalVisits: Int
    public let totalEncounters: Int
    public let topBarriers: [FactorFrequency]
    public let topFacilitators: [FactorFrequency]
    public let dependabilityBreakdown: [DependabilityCount]
    public let insights: [InsightItem]
    public let confidenceNote: String
}

/// Produces transparent, observation-backed patterns from local records.
public enum InsightsEngine {
    public static func analyze(visits: [Visit]) -> InsightsReport {
        let encounters = visits.flatMap(\.orderedEncounters)

        var barrierCounts: [String: (label: String, domain: ICFEnvironmentDomain, count: Int)] = [:]
        var facilitatorCounts: [String: (label: String, domain: ICFEnvironmentDomain, count: Int)] = [:]
        var depCounts: [SupportDependability: Int] = [
            .predictable: 0,
            .variable: 0,
            .uncertain: 0
        ]
        var domainBarrierCounts: [ICFEnvironmentDomain: Int] = [:]
        var domainFacilitatorCounts: [ICFEnvironmentDomain: Int] = [:]

        for encounter in encounters {
            for factor in encounter.factors {
                let key = factor.label.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                guard !key.isEmpty else { continue }

                switch factor.kind {
                case .barrier:
                    let curr = barrierCounts[key]
                    barrierCounts[key] = (factor.label, factor.domain, (curr?.count ?? 0) + 1)
                    domainBarrierCounts[factor.domain, default: 0] += 1
                case .facilitator:
                    let curr = facilitatorCounts[key]
                    facilitatorCounts[key] = (factor.label, factor.domain, (curr?.count ?? 0) + 1)
                    domainFacilitatorCounts[factor.domain, default: 0] += 1
                    let dep = factor.dependability ?? .predictable
                    depCounts[dep, default: 0] += 1
                }
            }
        }

        let topBarriers = barrierCounts.map { key, val in
            FactorFrequency(id: "b-\(key)", label: val.label, kind: .barrier, domain: val.domain, count: val.count)
        }
        .sorted { $0.count != $1.count ? $0.count > $1.count : $0.label < $1.label }

        let topFacilitators = facilitatorCounts.map { key, val in
            FactorFrequency(id: "f-\(key)", label: val.label, kind: .facilitator, domain: val.domain, count: val.count)
        }
        .sorted { $0.count != $1.count ? $0.count > $1.count : $0.label < $1.label }

        let dependabilityBreakdown = SupportDependability.allCases.map { dep in
            DependabilityCount(id: dep.rawValue, dependability: dep, count: depCounts[dep] ?? 0)
        }

        var insights: [InsightItem] = []

        if let strongestBarrierDomain = domainBarrierCounts.max(by: { $0.value < $1.value }), strongestBarrierDomain.value >= 2 {
            insights.append(
                InsightItem(
                    id: "domain-barrier-\(strongestBarrierDomain.key.rawValue)",
                    title: "\(strongestBarrierDomain.key.displayName) appeared most often as a barrier",
                    explanation: "Logged \(strongestBarrierDomain.value) times across your recorded experiences.",
                    evidenceCount: strongestBarrierDomain.value,
                    symbolName: strongestBarrierDomain.key.symbolName,
                    kind: .barrier
                )
            )
        }

        if let topFac = topFacilitators.first, topFac.count >= 2 {
            insights.append(
                InsightItem(
                    id: "top-fac-\(topFac.id)",
                    title: "\"\(topFac.label)\" repeatedly helped",
                    explanation: "Recorded as a helpful facilitator in \(topFac.count) encounter(s).",
                    evidenceCount: topFac.count,
                    symbolName: "hand.thumbsup.fill",
                    kind: .facilitator
                )
            )
        }

        let humanSupportEncounters = encounters.filter { $0.outcome == .completedWithHumanSupport }
        if !humanSupportEncounters.isEmpty {
            insights.append(
                InsightItem(
                    id: "human-support-count",
                    title: "\(humanSupportEncounters.count) activity moment(s) relied on human support",
                    explanation: "These successes depended on help from another person, which may not be available on every return visit.",
                    evidenceCount: humanSupportEncounters.count,
                    symbolName: "person.2.fill",
                    kind: nil
                )
            )
        }

        let adaptedEncounters = encounters.filter { $0.outcome == .adaptedAlternative }
        if !adaptedEncounters.isEmpty {
            insights.append(
                InsightItem(
                    id: "adapted-count",
                    title: "Alternative routes or pacing worked in \(adaptedEncounters.count) moment(s)",
                    explanation: "Documented adaptations can be reused in future visits or discussed during rehabilitation.",
                    evidenceCount: adaptedEncounters.count,
                    symbolName: "arrow.triangle.branch",
                    kind: .facilitator
                )
            )
        }

        let confidenceNote: String
        if visits.count < 3 {
            confidenceNote = "Limited history so far (\(visits.count) visit(s)). Patterns become clearer as you document more everyday experiences."
        } else {
            confidenceNote = "Summarised transparently from \(visits.count) recorded visits and \(encounters.count) activity moments stored on this device."
        }

        return InsightsReport(
            totalVisits: visits.count,
            totalEncounters: encounters.count,
            topBarriers: Array(topBarriers.prefix(6)),
            topFacilitators: Array(topFacilitators.prefix(6)),
            dependabilityBreakdown: dependabilityBreakdown,
            insights: insights,
            confidenceNote: confidenceNote
        )
    }
}
