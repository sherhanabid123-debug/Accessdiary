import Foundation
import SwiftData

@Model
public final class Encounter {
    public var id: UUID = UUID()
    public var visit: Visit?
    public var stageOrder: Int = 0
    public var journeyStageRaw: String = JourneyStage.general.rawValue
    public var activityAttempted: String = ""
    public var activityCategoryRaw: String = ActivityCategory.other.rawValue
    public var outcomeRaw: String = EncounterOutcome.completedWithDeviceOrFeature.rawValue
    public var notes: String = ""
    public var futureConsideration: String = ""
    public var recordedAt: Date = Date()
    public var isSampleData: Bool = false

    @Relationship(deleteRule: .cascade, inverse: \EnvironmentFactor.encounter)
    public var factors: [EnvironmentFactor] = []

    @Relationship(deleteRule: .cascade, inverse: \PhotoEvidence.encounter)
    public var photos: [PhotoEvidence] = []

    public init(
        id: UUID = UUID(),
        visit: Visit? = nil,
        stageOrder: Int = 0,
        journeyStage: JourneyStage = .general,
        activityAttempted: String,
        activityCategory: ActivityCategory = .other,
        outcome: EncounterOutcome = .completedWithDeviceOrFeature,
        notes: String = "",
        futureConsideration: String = "",
        recordedAt: Date = Date(),
        isSampleData: Bool = false
    ) {
        self.id = id
        self.visit = visit
        self.stageOrder = stageOrder
        self.journeyStageRaw = journeyStage.rawValue
        self.activityAttempted = activityAttempted
        self.activityCategoryRaw = activityCategory.rawValue
        self.outcomeRaw = outcome.rawValue
        self.notes = notes
        self.futureConsideration = futureConsideration
        self.recordedAt = recordedAt
        self.isSampleData = isSampleData
    }

    public var journeyStage: JourneyStage {
        get { JourneyStage(rawValue: journeyStageRaw) ?? .general }
        set { journeyStageRaw = newValue.rawValue }
    }

    public var activityCategory: ActivityCategory {
        get { ActivityCategory(rawValue: activityCategoryRaw) ?? .other }
        set { activityCategoryRaw = newValue.rawValue }
    }

    public var outcome: EncounterOutcome {
        get { EncounterOutcome(rawValue: outcomeRaw) ?? .completedWithDeviceOrFeature }
        set { outcomeRaw = newValue.rawValue }
    }

    public var barriers: [EnvironmentFactor] {
        factors.filter { $0.kind == .barrier }
    }

    public var facilitators: [EnvironmentFactor] {
        factors.filter { $0.kind == .facilitator }
    }
}
