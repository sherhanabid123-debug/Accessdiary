import Foundation

public enum ObservationSource: String, Sendable, Equatable {
    case personal
    case sample
    case mixed
}

public struct SourcedReminder: Identifiable, Sendable, Equatable {
    public let id: String
    public let text: String
    public let source: ObservationSource
    public let isUserAuthored: Bool

    public init(id: String, text: String, source: ObservationSource, isUserAuthored: Bool) {
        self.id = id
        self.text = text
        self.source = source
        self.isUserAuthored = isUserAuthored
    }
}

public struct SupportWarning: Identifiable, Sendable, Equatable {
    public let id: String
    public let factorLabel: String
    public let dependability: SupportDependability
    public let supportSource: SupportSource?
    public let stageName: String
    public let activity: String
    public let occurrenceCount: Int
    public let message: String
    public let source: ObservationSource

    public init(
        id: String,
        factorLabel: String,
        dependability: SupportDependability,
        supportSource: SupportSource?,
        stageName: String,
        activity: String,
        occurrenceCount: Int,
        message: String,
        source: ObservationSource = .personal
    ) {
        self.id = id
        self.factorLabel = factorLabel
        self.dependability = dependability
        self.supportSource = supportSource
        self.stageName = stageName
        self.activity = activity
        self.occurrenceCount = occurrenceCount
        self.message = message
        self.source = source
    }
}

public struct FactorCount: Identifiable, Sendable, Equatable {
    public let id: String
    public let label: String
    public let domain: ICFEnvironmentDomain
    public let count: Int
    public let dependability: SupportDependability?
    public let source: ObservationSource

    public init(
        id: String,
        label: String,
        domain: ICFEnvironmentDomain,
        count: Int,
        dependability: SupportDependability? = nil,
        source: ObservationSource = .personal
    ) {
        self.id = id
        self.label = label
        self.domain = domain
        self.count = count
        self.dependability = dependability
        self.source = source
    }
}

public struct PreparationBrief: Sendable, Equatable {
    public let placeName: String
    public let totalVisits: Int
    public let personalVisitCount: Int
    public let sampleVisitCount: Int
    public let lastVisitedAt: Date?
    public let verificationDisclaimer: String
    public let uncertainSupportWarnings: [SupportWarning]
    public let variableSupportNotes: [SupportWarning]
    public let recurringBarriers: [FactorCount]
    public let helpfulFacilitators: [FactorCount]
    public let futureReminders: [String]
    public let prepChecklist: [String]
    public let sourcedReminders: [SourcedReminder]
    public let latestOutcomeDescription: String?

    public var hasWarnings: Bool {
        !uncertainSupportWarnings.isEmpty || !variableSupportNotes.isEmpty
    }

    public var hasSampleObservations: Bool {
        sampleVisitCount > 0
    }

    public var hasMixedSources: Bool {
        personalVisitCount > 0 && sampleVisitCount > 0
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
                personalVisitCount: 0,
                sampleVisitCount: 0,
                lastVisitedAt: nil,
                verificationDisclaimer: "No visits recorded yet. Log your first experience here to build a personal preparation guide.",
                uncertainSupportWarnings: [],
                variableSupportNotes: [],
                recurringBarriers: [],
                helpfulFacilitators: [],
                futureReminders: [],
                prepChecklist: ["Record barriers, facilitators, and what helped during your first visit."],
                sourcedReminders: [],
                latestOutcomeDescription: nil
            )
        }

        let personalVisits = sortedVisits.filter { !$0.isSampleData }
        let sampleVisits = sortedVisits.filter { $0.isSampleData }
        let latestVisit = sortedVisits[0]
        let latestPersonalVisit = personalVisits.first

        var barrierMap: [String: (label: String, domain: ICFEnvironmentDomain, count: Int, isSample: Bool)] = [:]
        var facilitatorMap: [String: (label: String, domain: ICFEnvironmentDomain, count: Int, dep: SupportDependability, isSample: Bool)] = [:]
        var warningMap: [String: SupportWarning] = [:]

        for visit in sortedVisits {
            for encounter in visit.orderedEncounters {
                let isSample = visit.isSampleData || encounter.isSampleData
                let source: ObservationSource = isSample ? .sample : .personal
                let trimmedActivity = encounter.activityAttempted.trimmingCharacters(in: .whitespacesAndNewlines)
                let activityKey = trimmedActivity.lowercased()

                for factor in encounter.factors {
                    let normalizedLabel = factor.label.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                    guard !normalizedLabel.isEmpty else { continue }
                    let factorSourceKey = "\(normalizedLabel)|\(isSample)"

                    switch factor.kind {
                    case .barrier:
                        let current = barrierMap[factorSourceKey]
                        barrierMap[factorSourceKey] = (factor.label, factor.domain, (current?.count ?? 0) + 1, isSample)

                    case .facilitator:
                        let dep = factor.dependability ?? .predictable
                        let current = facilitatorMap[factorSourceKey]
                        let mergedDep = worseDependability(current?.dep, dep)
                        facilitatorMap[factorSourceKey] = (factor.label, factor.domain, (current?.count ?? 0) + 1, mergedDep, isSample)

                        if dep == .uncertain || dep == .variable {
                            let warningKey = "\(normalizedLabel)|\(activityKey)|\(isSample)"
                            let existing = warningMap[warningKey]
                            let nextCount = (existing?.occurrenceCount ?? 0) + 1
                            let message = makeWarningMessage(
                                factorLabel: factor.label,
                                dependability: dep,
                                activity: trimmedActivity,
                                stage: encounter.journeyStage
                            )
                            warningMap[warningKey] = SupportWarning(
                                id: warningKey,
                                factorLabel: factor.label,
                                dependability: dep,
                                supportSource: factor.supportSource,
                                stageName: encounter.journeyStage.displayName,
                                activity: trimmedActivity,
                                occurrenceCount: nextCount,
                                message: message,
                                source: source
                            )
                        }
                    }
                }
            }
        }

        // Prioritize personal observations before sample observations, then by frequency
        let sortWarnings: (SupportWarning, SupportWarning) -> Bool = { lhs, rhs in
            if lhs.source != rhs.source {
                return lhs.source == .personal
            }
            if lhs.occurrenceCount != rhs.occurrenceCount {
                return lhs.occurrenceCount > rhs.occurrenceCount
            }
            return lhs.factorLabel < rhs.factorLabel
        }

        let uncertainWarnings = warningMap.values
            .filter { $0.dependability == .uncertain }
            .sorted(by: sortWarnings)

        let variableWarnings = warningMap.values
            .filter { $0.dependability == .variable }
            .sorted(by: sortWarnings)

        let recurringBarriers = barrierMap.map { key, val in
            FactorCount(
                id: key,
                label: val.label,
                domain: val.domain,
                count: val.count,
                source: val.isSample ? .sample : .personal
            )
        }
        .sorted {
            if $0.source != $1.source { return $0.source == .personal }
            if $0.count != $1.count { return $0.count > $1.count }
            return $0.label < $1.label
        }

        let helpfulFacilitators = facilitatorMap.map { key, val in
            FactorCount(
                id: key,
                label: val.label,
                domain: val.domain,
                count: val.count,
                dependability: val.dep,
                source: val.isSample ? .sample : .personal
            )
        }
        .sorted {
            if $0.source != $1.source { return $0.source == .personal }
            if $0.count != $1.count { return $0.count > $1.count }
            return $0.label < $1.label
        }

        // Preserve user-authored future reminders verbatim (personal first, then sample)
        var seenReminderKeys = Set<String>()
        var futureReminders: [String] = []
        var sourcedReminders: [SourcedReminder] = []

        let orderedVisitsForReminders = personalVisits + sampleVisits
        for visit in orderedVisitsForReminders {
            for encounter in visit.orderedEncounters {
                let isSample = visit.isSampleData || encounter.isSampleData
                let source: ObservationSource = isSample ? .sample : .personal
                let trimmed = encounter.futureConsideration.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmed.isEmpty else { continue }

                let dedupeKey = "\(trimmed.lowercased())|\(isSample)"
                if !seenReminderKeys.contains(dedupeKey) {
                    seenReminderKeys.insert(dedupeKey)
                    if !futureReminders.contains(where: { $0.caseInsensitiveCompare(trimmed) == .orderedSame }) {
                        futureReminders.append(trimmed)
                    }
                    sourcedReminders.append(
                        SourcedReminder(
                            id: "user-\(encounter.id.uuidString)",
                            text: trimmed,
                            source: source,
                            isUserAuthored: true
                        )
                    )
                }
            }
        }

        // Add source-attributed generated reminders for uncertain/variable support and context
        for warning in uncertainWarnings {
            let activitySuffix = warning.activity.isEmpty ? "" : " (\(warning.activity))"
            sourcedReminders.append(
                SourcedReminder(
                    id: "uncertain-\(warning.id)",
                    text: "Confirm \"\(warning.factorLabel)\" or plan an alternative\(activitySuffix).",
                    source: warning.source,
                    isUserAuthored: false
                )
            )
        }
        for warning in variableWarnings {
            sourcedReminders.append(
                SourcedReminder(
                    id: "variable-\(warning.id)",
                    text: "Check availability on arrival for \"\(warning.factorLabel)\".",
                    source: warning.source,
                    isUserAuthored: false
                )
            )
        }

        if let personalAid = latestPersonalVisit?.mobilityAidSummary.trimmingCharacters(in: .whitespacesAndNewlines),
           !personalAid.isEmpty {
            sourcedReminders.append(
                SourcedReminder(
                    id: "aid-personal",
                    text: "Last personal visit used: \(personalAid).",
                    source: .personal,
                    isUserAuthored: false
                )
            )
        } else if let sampleAid = sampleVisits.first?.mobilityAidSummary.trimmingCharacters(in: .whitespacesAndNewlines),
                  !sampleAid.isEmpty {
            sourcedReminders.append(
                SourcedReminder(
                    id: "aid-sample",
                    text: "Sample visit noted: \(sampleAid).",
                    source: .sample,
                    isUserAuthored: false
                )
            )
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
                let unknownCount = latestVisit.orderedEncounters.filter { $0.outcome == .notRecorded }.count
                if blockedCount > 0 {
                    return "Last visit had \(blockedCount) incomplete stage(s) across \(latestVisit.encounters.count) recorded moments."
                } else if unknownCount > 0 {
                    return "The last visit doesn't say how \(unknownCount) of its \(latestVisit.encounters.count) stages went."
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
            personalVisitCount: personalVisits.count,
            sampleVisitCount: sampleVisits.count,
            lastVisitedAt: latestVisit.visitedAt,
            verificationDisclaimer: "Based on your recorded past experiences. Current conditions, staffing, and access features are not verified today.",
            uncertainSupportWarnings: uncertainWarnings,
            variableSupportNotes: variableWarnings,
            recurringBarriers: recurringBarriers,
            helpfulFacilitators: helpfulFacilitators,
            futureReminders: futureReminders,
            prepChecklist: checklist,
            sourcedReminders: sourcedReminders,
            latestOutcomeDescription: latestOutcomeDescription
        )
    }

    private static func makeWarningMessage(
        factorLabel: String,
        dependability: SupportDependability,
        activity: String,
        stage: JourneyStage
    ) -> String {
        let contextPhrase = formatActivityContext(activity: activity, stage: stage)
        let lowerLabel = factorLabel.lowercased()
        let alreadyEndsWithHelped = lowerLabel.hasSuffix("helped") || lowerLabel.contains("helped ")

        if dependability == .uncertain {
            if alreadyEndsWithHelped {
                return "\(factorLabel) \(contextPhrase). Availability on your next visit is uncertain."
            }
            return "\(factorLabel) helped \(contextPhrase). Availability on your next visit is uncertain."
        } else {
            if alreadyEndsWithHelped {
                return "\(factorLabel) \(contextPhrase), though availability can vary (e.g., occupied or out of service)."
            }
            return "\(factorLabel) helped \(contextPhrase), though availability can vary (e.g., occupied or out of service)."
        }
    }

    private static func formatActivityContext(activity: String, stage: JourneyStage) -> String {
        let trimmed = activity.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            if stage != .general {
                return "at the \(stage.displayName.lowercased())"
            }
            return "during a previous visit"
        }

        let loweredLeading = lowercaseLeadingWordIfAppropriate(trimmed)
        let firstWord = loweredLeading.split(separator: " ", maxSplits: 1).first.map(String.init) ?? ""
        if firstWord.hasSuffix("ing") {
            return "while \(loweredLeading)"
        }
        return "with \"\(trimmed)\""
    }

    private static func lowercaseLeadingWordIfAppropriate(_ text: String) -> String {
        guard let first = text.first, first.isUppercase else { return text }
        let secondIndex = text.index(after: text.startIndex)
        guard secondIndex < text.endIndex, text[secondIndex].isLowercase else {
            return text // Preserve acronyms like "KAFOs" or "ATM"
        }
        return first.lowercased() + text[secondIndex...]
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
