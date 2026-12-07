import Foundation

public struct SupportWarning: Identifiable, Sendable, Equatable {
    public let id: String
    public let factorLabel: String
    public let dependability: SupportDependability
    public let supportSource: SupportSource?
    public let stageName: String
    public let activity: String
    public let occurrenceCount: Int
    public let message: String

    public init(
        id: String,
        factorLabel: String,
        dependability: SupportDependability,
        supportSource: SupportSource?,
        stageName: String,
        activity: String,
        occurrenceCount: Int,
        message: String
    ) {
        self.id = id
        self.factorLabel = factorLabel
        self.dependability = dependability
        self.supportSource = supportSource
        self.stageName = stageName
        self.activity = activity
        self.occurrenceCount = occurrenceCount
        self.message = message
    }
}

public struct FactorCount: Identifiable, Sendable, Equatable {
    public let id: String
    public let label: String
    public let domain: ICFEnvironmentDomain
    public let count: Int
    public let dependability: SupportDependability?

    public init(
        id: String,
        label: String,
        domain: ICFEnvironmentDomain,
        count: Int,
        dependability: SupportDependability? = nil
    ) {
        self.id = id
        self.label = label
        self.domain = domain
        self.count = count
        self.dependability = dependability
    }
}

public struct PreparationBrief: Sendable, Equatable {
    public let placeName: String
    public let totalVisits: Int
    public let lastVisitedAt: Date?
    public let verificationDisclaimer: String
    public let uncertainSupportWarnings: [SupportWarning]
    public let variableSupportNotes: [SupportWarning]
    public let recurringBarriers: [FactorCount]
    public let helpfulFacilitators: [FactorCount]
    public let futureReminders: [String]
    public let prepChecklist: [String]
    public let latestOutcomeDescription: String?

    public var hasWarnings: Bool {
        !uncertainSupportWarnings.isEmpty || !variableSupportNotes.isEmpty
    }
}

/// Generates a "Before You Go" preparation brief strictly from a user's historical records.
public enum PreparationEngine {
    public static func makeBrief(for place: Place) -> PreparationBrief {
        let visits = place.sortedVisitsNewestFirst
        return makeBrief(placeName: place.name, visits: visits)
    }

    public static func makeBrief(placeName: String, visits: [Visit]) -> PreparationBrief {
        let sortedVisits = visits.sorted { $0.visitedAt > $1.visitedAt }
        guard !sortedVisits.isEmpty else {
            return PreparationBrief(
                placeName: placeName,
                totalVisits: 0,
                lastVisitedAt: nil,
                verificationDisclaimer: "No visits recorded yet. Log your first experience here to build a personal preparation guide.",
                uncertainSupportWarnings: [],
                variableSupportNotes: [],
                recurringBarriers: [],
                helpfulFacilitators: [],
                futureReminders: [],
                prepChecklist: ["Record barriers, facilitators, and what helped during your first visit."],
                latestOutcomeDescription: nil
            )
        }

        let latestVisit = sortedVisits[0]
        let allEncounters = sortedVisits.flatMap(\.orderedEncounters)

        var barrierMap: [String: (label: String, domain: ICFEnvironmentDomain, count: Int)] = [:]
        var facilitatorMap: [String: (label: String, domain: ICFEnvironmentDomain, count: Int, dep: SupportDependability)] = [:]
        var warningMap: [String: SupportWarning] = [:]

        for encounter in allEncounters {
            for factor in encounter.factors {
                let normalizedKey = factor.label.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                guard !normalizedKey.isEmpty else { continue }

                switch factor.kind {
                case .barrier:
                    let current = barrierMap[normalizedKey]
                    barrierMap[normalizedKey] = (factor.label, factor.domain, (current?.count ?? 0) + 1)

                case .facilitator:
                    let dep = factor.dependability ?? .predictable
                    let current = facilitatorMap[normalizedKey]
                    let mergedDep = worseDependability(current?.dep, dep)
                    facilitatorMap[normalizedKey] = (factor.label, factor.domain, (current?.count ?? 0) + 1, mergedDep)

                    if dep == .uncertain || dep == .variable {
                        let existing = warningMap[normalizedKey]
                        let nextCount = (existing?.occurrenceCount ?? 0) + 1
                        let message: String
                        if dep == .uncertain {
                            message = "\"\(factor.label)\" helped during \(encounter.journeyStage.displayName.lowercased()), but may not be available on your next visit."
                        } else {
                            message = "\"\(factor.label)\" was helpful, though its availability can vary (e.g., occupied or out of service)."
                        }
                        warningMap[normalizedKey] = SupportWarning(
                            id: normalizedKey,
                            factorLabel: factor.label,
                            dependability: dep,
                            supportSource: factor.supportSource,
                            stageName: encounter.journeyStage.displayName,
                            activity: encounter.activityAttempted,
                            occurrenceCount: nextCount,
                            message: message
                        )
                    }
                }
            }
        }

        let uncertainWarnings = warningMap.values
            .filter { $0.dependability == .uncertain }
            .sorted { $0.occurrenceCount > $1.occurrenceCount }

        let variableWarnings = warningMap.values
            .filter { $0.dependability == .variable }
            .sorted { $0.occurrenceCount > $1.occurrenceCount }

        let recurringBarriers = barrierMap.map { key, val in
            FactorCount(id: key, label: val.label, domain: val.domain, count: val.count)
        }
        .sorted { $0.count != $1.count ? $0.count > $1.count : $0.label < $1.label }

        let helpfulFacilitators = facilitatorMap.map { key, val in
            FactorCount(id: key, label: val.label, domain: val.domain, count: val.count, dependability: val.dep)
        }
        .sorted { $0.count != $1.count ? $0.count > $1.count : $0.label < $1.label }

        var seenReminders = Set<String>()
        var futureReminders: [String] = []
        for encounter in allEncounters {
            let trimmed = encounter.futureConsideration.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            let key = trimmed.lowercased()
            if !seenReminders.contains(key) {
                seenReminders.insert(key)
                futureReminders.append(trimmed)
            }
        }

        var checklist: [String] = []
        if !uncertainWarnings.isEmpty {
            let labels = uncertainWarnings.prefix(2).map(\.factorLabel).joined(separator: ", ")
            checklist.append("Confirm support or plan an alternative before relying on: \(labels).")
        }
        if !variableWarnings.isEmpty {
            let labels = variableWarnings.prefix(2).map(\.factorLabel).joined(separator: ", ")
            checklist.append("Check availability on arrival for: \(labels).")
        }
        if let firstReminder = futureReminders.first {
            checklist.append(firstReminder)
        }
        if !latestVisit.mobilityAidSummary.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            checklist.append("Last visit used: \(latestVisit.mobilityAidSummary).")
        }
        if checklist.isEmpty, let topBarrier = recurringBarriers.first {
            checklist.append("Plan ahead for previously noted barrier: \(topBarrier.label).")
        }

        let latestOutcomeDescription: String? = {
            guard let primaryEncounter = latestVisit.orderedEncounters.first else { return nil }
            if latestVisit.isMultiStageJourney {
                let humanCount = latestVisit.orderedEncounters.filter { $0.outcome == .completedWithHumanSupport }.count
                let blockedCount = latestVisit.orderedEncounters.filter { $0.outcome == .didNotComplete }.count
                if blockedCount > 0 {
                    return "Last visit had \(blockedCount) incomplete stage(s) across \(latestVisit.encounters.count) recorded moments."
                } else if humanCount > 0 {
                    return "Last visit completed across \(latestVisit.encounters.count) stages (\(humanCount) relied on human support)."
                }
                return "Last visit completed across \(latestVisit.encounters.count) recorded journey stages."
            }
            return "\(primaryEncounter.activityAttempted): \(primaryEncounter.outcome.displayName)"
        }()

        return PreparationBrief(
            placeName: placeName,
            totalVisits: sortedVisits.count,
            lastVisitedAt: latestVisit.visitedAt,
            verificationDisclaimer: "Based on your recorded past experiences. Current conditions, staffing, and access features are not verified today.",
            uncertainSupportWarnings: uncertainWarnings,
            variableSupportNotes: variableWarnings,
            recurringBarriers: recurringBarriers,
            helpfulFacilitators: helpfulFacilitators,
            futureReminders: futureReminders,
            prepChecklist: checklist,
            latestOutcomeDescription: latestOutcomeDescription
        )
    }

    private static func worseDependability(_ lhs: SupportDependability?, _ rhs: SupportDependability) -> SupportDependability {
        guard let lhs else { return rhs }
        let rank: (SupportDependability) -> Int = { dep in
            switch dep {
            case .predictable: return 0
            case .variable: return 1
            case .uncertain: return 2
            }
        }
        return rank(lhs) >= rank(rhs) ? lhs : rhs
    }
}
