import Foundation

public struct VisitSummarySnapshot: Sendable, Equatable {
    public let visitID: UUID
    public let title: String
    public let visitedAt: Date
    public let mobilityAidSummary: String
    public let energyContext: EnergyContext
    public let contextNote: String
    public let isSample: Bool

    public init(visit: Visit) {
        self.visitID = visit.id
        self.title = visit.title
        self.visitedAt = visit.visitedAt
        self.mobilityAidSummary = visit.mobilityAidSummary.trimmingCharacters(in: .whitespacesAndNewlines)
        self.energyContext = visit.energyContext
        self.contextNote = visit.contextNote.trimmingCharacters(in: .whitespacesAndNewlines)
        self.isSample = visit.isSampleData
    }
}

/// How the support recorded at one stage differed. It describes the records, not the person's ability.
public enum StageChange: Sendable, Equatable {
    case completedOnlyLater
    case completedOnlyEarlier
    case completedOnNeither
    case moreDependable
    case lessDependable
    /// Similar support, but different barriers or helpers were recorded.
    case similarSupport
    case sameRecord
    /// At least one visit doesn't say what helped, or how it went.
    case notEnoughRecorded
    /// Single moments about different activities, so a comparison would mean nothing.
    case differentActivities
    case earlierOnly
    case laterOnly

    public var summary: String {
        switch self {
        case .completedOnlyLater: return "Completed on the later visit, but not the earlier one"
        case .completedOnlyEarlier: return "Couldn't be completed on the later visit"
        case .completedOnNeither: return "Couldn't be completed on either visit"
        case .moreDependable: return "More dependable support on the later visit"
        case .lessDependable: return "Less dependable support on the later visit"
        case .similarSupport: return "Similar support, with different details"
        case .sameRecord: return "Recorded the same way on both visits"
        case .notEnoughRecorded: return "Not enough recorded to compare support"
        case .differentActivities: return "Different activities, so support isn't compared"
        case .earlierOnly: return "Only recorded on the earlier visit"
        case .laterOnly: return "Only recorded on the later visit"
        }
    }
}

public struct StageComparison: Identifiable, Sendable, Equatable {
    public var id: JourneyStage { stage }
    public let stage: JourneyStage
    /// Everything recorded at this stage. A stage can appear more than once in a visit.
    public let earlier: [RouteStage]
    public let later: [RouteStage]
    public let change: StageChange
}

public struct VisitComparison: Sendable, Equatable {
    public let earlier: VisitSummarySnapshot
    public let later: VisitSummarySnapshot
    public let stages: [StageComparison]
    public let headline: String
    public let interpretationNote: String
}

/// Compares two recorded visits stage by stage, using the same support rules as `RouteEngine`.
public enum VisitComparisonEngine {
    public static func compare(_ first: Visit, _ second: Visit) -> VisitComparison {
        let (earlierVisit, laterVisit) = first.visitedAt <= second.visitedAt ? (first, second) : (second, first)
        let earlier = VisitSummarySnapshot(visit: earlierVisit)
        let later = VisitSummarySnapshot(visit: laterVisit)

        let earlierByStage = Dictionary(grouping: earlierVisit.orderedEncounters, by: \.journeyStage)
        let laterByStage = Dictionary(grouping: laterVisit.orderedEncounters, by: \.journeyStage)

        let stages: [StageComparison] = JourneyStage.allCases.compactMap { stage in
            let before = earlierByStage[stage] ?? []
            let after = laterByStage[stage] ?? []
            guard !before.isEmpty || !after.isEmpty else { return nil }
            return StageComparison(
                stage: stage,
                earlier: before.map(RouteStage.init),
                later: after.map(RouteStage.init),
                change: change(at: stage, from: before, to: after)
            )
        }

        return VisitComparison(
            earlier: earlier,
            later: later,
            stages: stages,
            headline: headline(for: stages),
            interpretationNote: note(earlier, later)
        )
    }

    // MARK: - One stage

    private static func change(at stage: JourneyStage, from before: [Encounter], to after: [Encounter]) -> StageChange {
        guard let old = before.map(RouteEngine.support).max() else { return .laterOnly }
        guard let new = after.map(RouteEngine.support).max() else { return .earlierOnly }

        // "Single moment" isn't a real stage, so two of them may have nothing to do with each other.
        if stage == .general, Set(before.map(\.activityCategory)) != Set(after.map(\.activityCategory)) {
            return .differentActivities
        }

        // Not saying how it went isn't the same as completing it.
        let oldUnknown = before.contains { $0.outcome == .notRecorded }
        let newUnknown = after.contains { $0.outcome == .notRecorded }
        switch (old == .blocked, new == .blocked) {
        case (true, true): return .completedOnNeither
        case (true, false): return newUnknown ? .notEnoughRecorded : .completedOnlyLater
        case (false, true): return .completedOnlyEarlier
        case (false, false): break
        }
        guard !oldUnknown, !newUnknown else { return .notEnoughRecorded }

        guard let oldLevel = level(old), let newLevel = level(new) else { return .notEnoughRecorded }
        if newLevel < oldLevel { return .moreDependable }
        if newLevel > oldLevel { return .lessDependable }
        return details(before) == details(after) ? .sameRecord : .similarSupport
    }

    /// Needing nothing and using a fixed feature are equally repeatable. Ranking one above the other
    /// would judge the person rather than the support. `nil` means the record can't be compared.
    private static func level(_ support: RouteSupport) -> Int? {
        switch support {
        case .independent, .predictable: return 0
        case .variable: return 1
        case .uncertain: return 2
        case .notRecorded, .blocked: return nil
        }
    }

    private static func details(_ encounters: [Encounter]) -> Set<String> {
        Set(encounters.map(\.outcome.rawValue))
            .union(encounters.flatMap(\.factors).map { "\($0.kind.rawValue):\($0.label)" })
    }

    // MARK: - Whole visit

    private static func headline(for stages: [StageComparison]) -> String {
        func names(_ change: StageChange) -> String? {
            let matching = stages.filter { $0.change == change }.map(\.stage.displayName)
            return matching.isEmpty ? nil : matching.formatted(.list(type: .and).locale(Locale(identifier: "en_US")))
        }

        let shared = stages.filter { ![.earlierOnly, .laterOnly, .differentActivities].contains($0.change) }
        guard !shared.isEmpty else {
            return "These visits don't share a stage, so support can't be compared."
        }

        var sentences: [String] = []
        if let blocked = names(.completedOnlyEarlier) {
            sentences.append("Couldn't be completed on the later visit: \(blocked).")
        }
        if let blocked = names(.completedOnNeither) {
            sentences.append("Couldn't be completed on either visit: \(blocked).")
        }
        if let completed = names(.completedOnlyLater) {
            sentences.append("Completed on the later visit, but not the earlier one: \(completed).")
        }
        if let better = names(.moreDependable) {
            sentences.append("More dependable support on the later visit: \(better).")
        }
        if let worse = names(.lessDependable) {
            sentences.append("Less dependable support on the later visit: \(worse).")
        }
        if let unclear = names(.notEnoughRecorded) {
            sentences.append("Not enough recorded to compare: \(unclear).")
        }
        return sentences.isEmpty
            ? "Support was about as dependable on both visits at the stages they share."
            : sentences.joined(separator: "\n")
    }

    private static func note(_ earlier: VisitSummarySnapshot, _ later: VisitSummarySnapshot) -> String {
        var differences: [String] = []
        // A blank is unknown, so it never counts as a difference.
        if !earlier.mobilityAidSummary.isEmpty, !later.mobilityAidSummary.isEmpty,
           earlier.mobilityAidSummary != later.mobilityAidSummary {
            differences.append("equipment")
        }
        if earlier.energyContext != .unspecified, later.energyContext != .unspecified,
           earlier.energyContext != later.energyContext {
            differences.append("energy")
        }

        let also = differences.isEmpty ? "" : "\(differences.joined(separator: " and ").capitalizedFirstLetter) also differed. "
        return also + "Differences can come from the place, route, equipment, help, or timing, not physical capacity alone. "
            + "Something missing from one visit may just not have been recorded."
    }
}

private extension String {
    var capitalizedFirstLetter: String { prefix(1).uppercased() + dropFirst() }
}
