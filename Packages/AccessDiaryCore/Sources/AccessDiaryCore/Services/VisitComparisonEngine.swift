import Foundation

public struct VisitSummarySnapshot: Sendable, Equatable {
    public let visitID: UUID
    public let title: String
    public let visitedAt: Date
    public let mobilityAidSummary: String
    public let energyContext: EnergyContext
    public let contextNote: String
    public let stageCount: Int
    public let barrierLabels: [String]
    public let facilitatorLabels: [String]
    public let uncertainSupportCount: Int

    public init(visit: Visit) {
        self.visitID = visit.id
        self.title = visit.title
        self.visitedAt = visit.visitedAt
        self.mobilityAidSummary = visit.mobilityAidSummary
        self.energyContext = visit.energyContext
        self.contextNote = visit.contextNote
        self.stageCount = visit.encounters.count
        self.barrierLabels = visit.allFactors.filter { $0.kind == .barrier }.map(\.label)
        self.facilitatorLabels = visit.allFactors.filter { $0.kind == .facilitator }.map(\.label)
        self.uncertainSupportCount = visit.uncertainSupportCount
    }
}

public struct StageComparison: Identifiable, Sendable, Equatable {
    public let id: String
    public let stage: JourneyStage
    public let earlierActivity: String?
    public let laterActivity: String?
    public let earlierOutcome: EncounterOutcome?
    public let laterOutcome: EncounterOutcome?
    public let earlierBarriers: [String]
    public let laterBarriers: [String]
    public let earlierFacilitators: [String]
    public let laterFacilitators: [String]
    public let changeSummary: String
}

public struct VisitComparison: Sendable, Equatable {
    public let earlier: VisitSummarySnapshot
    public let later: VisitSummarySnapshot
    public let contextChanges: [String]
    public let stageComparisons: [StageComparison]
    public let keyObservations: [String]
    public let interpretationNote: String
}

/// Compares two visits while preserving environmental, equipment, and fatigue context.
public enum VisitComparisonEngine {
    public static func compare(_ first: Visit, _ second: Visit) -> VisitComparison {
        let ordered = [first, second].sorted { $0.visitedAt < $1.visitedAt }
        let earlierVisit = ordered[0]
        let laterVisit = ordered[1]

        let earlierSnapshot = VisitSummarySnapshot(visit: earlierVisit)
        let laterSnapshot = VisitSummarySnapshot(visit: laterVisit)

        var contextChanges: [String] = []
        let earlierAid = earlierVisit.mobilityAidSummary.trimmingCharacters(in: .whitespacesAndNewlines)
        let laterAid = laterVisit.mobilityAidSummary.trimmingCharacters(in: .whitespacesAndNewlines)
        if earlierAid != laterAid {
            let eText = earlierAid.isEmpty ? "None noted" : earlierAid
            let lText = laterAid.isEmpty ? "None noted" : laterAid
            contextChanges.append("Equipment / mobility context: \"\(eText)\" → \"\(lText)\"")
        } else if !laterAid.isEmpty {
            contextChanges.append("Same equipment noted on both visits: \(laterAid)")
        }

        if earlierVisit.energyContext != laterVisit.energyContext {
            contextChanges.append("Energy context: \(earlierVisit.energyContext.displayName) → \(laterVisit.energyContext.displayName)")
        }

        let earlierNote = earlierVisit.contextNote.trimmingCharacters(in: .whitespacesAndNewlines)
        let laterNote = laterVisit.contextNote.trimmingCharacters(in: .whitespacesAndNewlines)
        if !earlierNote.isEmpty || !laterNote.isEmpty, earlierNote != laterNote {
            contextChanges.append("Visit notes differed — review surrounding conditions below.")
        }

        let earlierByStage = Dictionary(grouping: earlierVisit.orderedEncounters, by: \.journeyStage)
        let laterByStage = Dictionary(grouping: laterVisit.orderedEncounters, by: \.journeyStage)

        var stageComparisons: [StageComparison] = []
        var keyObservations: [String] = []

        for stage in JourneyStage.allCases {
            let eList = earlierByStage[stage] ?? []
            let lList = laterByStage[stage] ?? []
            guard !eList.isEmpty || !lList.isEmpty else { continue }

            let eEnc = eList.first
            let lEnc = lList.first

            let eBarriers = eList.flatMap(\.barriers).map(\.label)
            let lBarriers = lList.flatMap(\.barriers).map(\.label)
            let eFacs = eList.flatMap(\.facilitators).map(\.label)
            let lFacs = lList.flatMap(\.facilitators).map(\.label)

            let changeSummary: String
            switch (eEnc, lEnc) {
            case let (e?, l?):
                if e.outcome != l.outcome {
                    changeSummary = "Outcome shifted from \"\(e.outcome.shortLabel)\" to \"\(l.outcome.shortLabel)\"."
                    keyObservations.append("\(stage.displayName): \(changeSummary)")
                } else if Set(eFacs) != Set(lFacs) {
                    changeSummary = "Same outcome (\"\(l.outcome.shortLabel)\"), using different facilitators or strategies."
                    keyObservations.append("\(stage.displayName): \(changeSummary)")
                } else if Set(eBarriers) != Set(lBarriers) {
                    changeSummary = "Recorded environmental barriers changed between visits."
                } else {
                    changeSummary = "Similar experience recorded across both visits."
                }
            case (.some, .none):
                changeSummary = "Recorded in the earlier visit only."
            case (.none, .some):
                changeSummary = "Newly recorded in the later visit."
            case (.none, .none):
                changeSummary = ""
            }

            stageComparisons.append(
                StageComparison(
                    id: stage.rawValue,
                    stage: stage,
                    earlierActivity: eEnc?.activityAttempted,
                    laterActivity: lEnc?.activityAttempted,
                    earlierOutcome: eEnc?.outcome,
                    laterOutcome: lEnc?.outcome,
                    earlierBarriers: eBarriers,
                    laterBarriers: lBarriers,
                    earlierFacilitators: eFacs,
                    laterFacilitators: lFacs,
                    changeSummary: changeSummary
                )
            )
        }

        if earlierSnapshot.uncertainSupportCount > laterSnapshot.uncertainSupportCount {
            keyObservations.append("Later visit relied less on uncertain human or temporary support (\(earlierSnapshot.uncertainSupportCount) → \(laterSnapshot.uncertainSupportCount)).")
        } else if laterSnapshot.uncertainSupportCount > earlierSnapshot.uncertainSupportCount {
            keyObservations.append("Later visit relied more on uncertain support (\(earlierSnapshot.uncertainSupportCount) → \(laterSnapshot.uncertainSupportCount)).")
        }

        if keyObservations.isEmpty {
            keyObservations.append("Compare individual stage barriers, facilitators, and notes below to discuss what felt easier or harder.")
        }

        return VisitComparison(
            earlier: earlierSnapshot,
            later: laterSnapshot,
            contextChanges: contextChanges,
            stageComparisons: stageComparisons,
            keyObservations: keyObservations,
            interpretationNote: "Differences between visits can reflect environmental changes, alternative routes, equipment, assistance, fatigue, or timing—not physical capacity alone."
        )
    }
}
