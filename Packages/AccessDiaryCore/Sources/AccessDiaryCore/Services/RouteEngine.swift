import Foundation

/// How far the support at one stage of a recorded journey can be counted on next time.
/// Cases run from most to least dependable.
public enum RouteSupport: Int, CaseIterable, Sendable, Comparable {
    /// Completed independently, with nothing recorded as needed.
    case independent
    case predictable
    case variable
    /// The record doesn't say what helped, or doesn't say how it went.
    case notRecorded
    case uncertain
    /// The activity could not be completed.
    case blocked

    public static func < (lhs: RouteSupport, rhs: RouteSupport) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    init(_ dependability: SupportDependability) {
        switch dependability {
        case .predictable: self = .predictable
        case .variable: self = .variable
        case .uncertain: self = .uncertain
        }
    }
}

/// Help that is known to have happened but isn't fully described in the record.
public enum SupportGap: Sendable, Equatable {
    /// Someone helped, but no person was added.
    case person
    /// Something helped, but nothing was added.
    case everything
    /// The record doesn't say how it went, so it may not have been completed.
    case outcome
}

public struct RouteHelper: Identifiable, Sendable, Equatable {
    public let id: UUID
    public let label: String
    public let dependability: SupportDependability
}

public struct RouteStage: Identifiable, Sendable, Equatable {
    public let id: UUID
    public let stage: JourneyStage
    public let activity: String
    public let support: RouteSupport
    public let helpers: [RouteHelper]
    public let barriers: [String]
    public let gap: SupportGap?
    public let outcome: EncounterOutcome

    init(_ encounter: Encounter) {
        id = encounter.id
        stage = encounter.journeyStage
        activity = encounter.activityAttempted
        support = RouteEngine.support(for: encounter)
        helpers = encounter.facilitators
            .map { RouteHelper(id: $0.id, label: $0.label, dependability: $0.dependability ?? .predictable) }
            .sorted { $0.label < $1.label }
        barriers = encounter.barriers.map(\.label).sorted()
        gap = RouteEngine.supportGap(for: encounter)
        outcome = encounter.outcome
    }
}

/// One journey exactly as it was recorded. Stages are never combined from different visits.
public struct RouteOption: Identifiable, Sendable, Equatable {
    public let id: UUID
    public let title: String
    public let visitedAt: Date
    public let mobilityAidSummary: String
    public let isSample: Bool
    public let stages: [RouteStage]

    /// The least dependable support anywhere on the journey.
    public var weakestSupport: RouteSupport {
        stages.map(\.support).max() ?? .notRecorded
    }

    public var isComplete: Bool {
        weakestSupport != .blocked
    }

    /// True when the record doesn't say how at least one stage went.
    public var hasUnrecordedOutcome: Bool {
        stages.contains { $0.outcome == .notRecorded }
    }

    func support(at stage: JourneyStage) -> RouteSupport? {
        stages.filter { $0.stage == stage }.map(\.support).max()
    }
}

public struct RouteSelection: Sendable, Equatable {
    /// `nil` when every recorded journey had a stage that could not be completed.
    public let recommended: RouteOption?
    /// The remaining journeys, best first, with incomplete ones last.
    public let alternatives: [RouteOption]
    public let reason: String
}

/// Picks the most dependable journey already recorded at a place.
/// It describes past visits only and makes no claim about conditions today.
public enum RouteEngine {
    public static func selectRoute(for place: Place) -> RouteSelection? {
        selectRoute(from: place.visits)
    }

    /// Returns `nil` when there is no multi-stage journey to show.
    public static func selectRoute(from visits: [Visit]) -> RouteSelection? {
        let journeys = visits.compactMap(makeOption)
        // The user's own journeys always replace sample ones; the two are never ranked together.
        let personal = journeys.filter { !$0.isSample }
        let options = personal.isEmpty ? journeys : personal
        guard !options.isEmpty else { return nil }

        let complete = options.filter(\.isComplete)
        let incomplete = options.filter { !$0.isComplete }.sorted { $0.visitedAt > $1.visitedAt }
        guard !complete.isEmpty else {
            return RouteSelection(
                recommended: nil,
                alternatives: incomplete,
                reason: "Every journey recorded here had a stage that could not be completed."
            )
        }

        let ranked = complete
            .map { (option: $0, score: Score(option: $0, comparedWith: complete)) }
            .sorted { $0.score.isBetter(than: $1.score) }

        return RouteSelection(
            recommended: ranked[0].option,
            alternatives: ranked.dropFirst().map(\.option) + incomplete,
            reason: ranked.count == 1
                ? onlyChoiceReason(ranked[0].option, hasIncomplete: !incomplete.isEmpty)
                : ranked[0].score.reasonForBeating(ranked[1].score)
        )
    }

    private static func onlyChoiceReason(_ option: RouteOption, hasIncomplete: Bool) -> String {
        // Without every outcome, the journey can't be called complete.
        guard option.hasUnrecordedOutcome else { return "This is the only complete journey recorded here." }
        return hasIncomplete
            ? "Every other journey recorded here had a stage that could not be completed."
            : "This is the only journey recorded here."
    }

    // MARK: - Reading one visit

    private static func makeOption(from visit: Visit) -> RouteOption? {
        let encounters = visit.orderedEncounters
        guard encounters.filter({ $0.journeyStage != .general }).count >= 2 else { return nil }

        return RouteOption(
            id: visit.id,
            title: visit.title,
            visitedAt: visit.visitedAt,
            mobilityAidSummary: visit.mobilityAidSummary,
            isSample: visit.isSampleData,
            stages: encounters.map(RouteStage.init)
        )
    }

    /// A stage is only as dependable as the least dependable thing that helped.
    public static func support(for encounter: Encounter) -> RouteSupport {
        guard encounter.outcome != .didNotComplete else { return .blocked }

        let recorded = encounter.facilitators
            .map { RouteSupport($0.dependability ?? .predictable) }
            .max()

        switch encounter.outcome {
        case .completedWithHumanSupport:
            // Someone helped. If they weren't added as a facilitator, don't assume they'll be there again.
            return personWasRecorded(encounter) ? (recorded ?? .uncertain) : .uncertain
        case .completedIndependently:
            return recorded ?? .independent
        case .notRecorded:
            // Something may have helped, but that doesn't mean it was completed.
            return max(recorded ?? .notRecorded, .notRecorded)
        default:
            return recorded ?? .notRecorded
        }
    }

    /// What the record leaves out about the help received, or `nil` when nothing is known to be missing.
    public static func supportGap(for encounter: Encounter) -> SupportGap? {
        if encounter.outcome == .notRecorded { return .outcome }
        if encounter.outcome == .completedWithHumanSupport && !personWasRecorded(encounter) { return .person }
        return support(for: encounter) == .notRecorded ? .everything : nil
    }

    private static func personWasRecorded(_ encounter: Encounter) -> Bool {
        encounter.facilitators.contains {
            $0.supportSource == .staffAssistance
                || $0.supportSource == .passerbyAssistance
                || $0.domain == .humanSupport
        }
    }

    // MARK: - Ranking

    /// Compared from top to bottom; the first difference decides.
    private struct Score {
        let hasEntrance: Bool
        let unrecordedOutcomes: Int
        let uncertain: Int
        let notRecorded: Int
        let variable: Int
        let missingStages: Int
        let barriers: Int
        let visitedAt: Date

        init(option: RouteOption, comparedWith all: [RouteOption]) {
            let ownStages = Set(option.stages.map(\.stage))
            let missing = Set(all.flatMap { $0.stages.map(\.stage) })
                .subtracting(ownStages)
                .subtracting([.general])

            // A stage left out of this record might have been just as hard as it was on another visit,
            // so assume the worst support recorded there. Gaps can never make a journey look better.
            let assumed = missing.compactMap { stage in
                all.compactMap { $0.support(at: stage) }.max()
            }
            let supports = option.stages.map(\.support) + assumed

            hasEntrance = ownStages.contains(.entrance)
            unrecordedOutcomes = option.stages.filter { $0.outcome == .notRecorded }.count
                + missing.filter { stage in
                    all.contains { $0.stages.contains { $0.stage == stage && $0.outcome == .notRecorded } }
                }.count
            uncertain = supports.filter { $0 == .uncertain }.count
            notRecorded = supports.filter { $0 == .notRecorded }.count
            variable = supports.filter { $0 == .variable }.count
            missingStages = missing.count
            barriers = option.stages.reduce(0) { $0 + $1.barriers.count }
            visitedAt = option.visitedAt
        }

        func isBetter(than other: Score) -> Bool {
            if hasEntrance != other.hasEntrance { return hasEntrance }
            if unrecordedOutcomes != other.unrecordedOutcomes { return unrecordedOutcomes < other.unrecordedOutcomes }
            if uncertain != other.uncertain { return uncertain < other.uncertain }
            if notRecorded != other.notRecorded { return notRecorded < other.notRecorded }
            if variable != other.variable { return variable < other.variable }
            if missingStages != other.missingStages { return missingStages < other.missingStages }
            if barriers != other.barriers { return barriers < other.barriers }
            return visitedAt > other.visitedAt
        }

        /// Explains the same first difference that `isBetter` used.
        func reasonForBeating(_ other: Score) -> String {
            if hasEntrance != other.hasEntrance {
                return "This journey includes a record of getting through the entrance."
            }
            if unrecordedOutcomes != other.unrecordedOutcomes {
                return "This journey has a clearer record of how each stage went."
            }
            if uncertain != other.uncertain {
                return uncertain == 0
                    ? "No stage was recorded as relying on help that may not be there next time."
                    : "Fewer stages depended, or may have depended, on help that might not be there next time."
            }
            if notRecorded != other.notRecorded {
                return "This journey has a clearer record of what helped."
            }
            if variable != other.variable {
                return "Fewer stages depended, or may have depended, on things that can be busy, moved, or out of service."
            }
            if missingStages != other.missingStages {
                return "Support was similar, and this journey has the more complete record."
            }
            if barriers != other.barriers {
                return "Support was similar, and this journey had fewer recorded barriers."
            }
            return "Support was similar, and this is the more recent journey."
        }
    }
}
