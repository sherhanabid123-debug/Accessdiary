import Foundation
import SwiftData

@Model
public final class Visit {
    public var id: UUID = UUID()
    public var place: Place?
    public var visitedAt: Date = Date()
    public var title: String = ""
    public var contextNote: String = ""
    public var mobilityAidSummary: String = ""
    public var energyContextRaw: String = EnergyContext.unspecified.rawValue
    public var isSampleData: Bool = false

    @Relationship(deleteRule: .cascade, inverse: \Encounter.visit)
    public var encounters: [Encounter] = []

    public init(
        id: UUID = UUID(),
        place: Place? = nil,
        visitedAt: Date = Date(),
        title: String,
        contextNote: String = "",
        mobilityAidSummary: String = "",
        energyContext: EnergyContext = .unspecified,
        isSampleData: Bool = false
    ) {
        self.id = id
        self.place = place
        self.visitedAt = visitedAt
        self.title = title
        self.contextNote = contextNote
        self.mobilityAidSummary = mobilityAidSummary
        self.energyContextRaw = energyContext.rawValue
        self.isSampleData = isSampleData
    }

    public var energyContext: EnergyContext {
        get { EnergyContext(rawValue: energyContextRaw) ?? .unspecified }
        set { energyContextRaw = newValue.rawValue }
    }

    public var orderedEncounters: [Encounter] {
        encounters.sorted {
            if $0.stageOrder != $1.stageOrder {
                return $0.stageOrder < $1.stageOrder
            }
            return $0.recordedAt < $1.recordedAt
        }
    }

    public var isMultiStageJourney: Bool {
        encounters.count > 1
    }

    public var allFactors: [EnvironmentFactor] {
        orderedEncounters.flatMap(\.factors)
    }

    public var uncertainSupportCount: Int {
        allFactors.filter { $0.kind == .facilitator && $0.dependability == .uncertain }.count
    }
}
