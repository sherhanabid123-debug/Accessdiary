import Foundation
import SwiftData

@Model
public final class FunctionalGoal {
    public var id: UUID = UUID()
    public var title: String = ""
    public var rationale: String = ""
    public var preferredStrategy: String = ""
    public var statusRaw: String = GoalStatus.active.rawValue
    public var relatedPlace: Place?
    public var relatedActivityCategoryRaw: String?
    public var createdAt: Date = Date()
    public var updatedAt: Date = Date()
    public var isSampleData: Bool = false

    public init(
        id: UUID = UUID(),
        title: String,
        rationale: String = "",
        preferredStrategy: String = "",
        status: GoalStatus = .active,
        relatedPlace: Place? = nil,
        relatedActivityCategory: ActivityCategory? = nil,
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        isSampleData: Bool = false
    ) {
        self.id = id
        self.title = title
        self.rationale = rationale
        self.preferredStrategy = preferredStrategy
        self.statusRaw = status.rawValue
        self.relatedPlace = relatedPlace
        self.relatedActivityCategoryRaw = relatedActivityCategory?.rawValue
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.isSampleData = isSampleData
    }

    public var status: GoalStatus {
        get { GoalStatus(rawValue: statusRaw) ?? .active }
        set { statusRaw = newValue.rawValue }
    }

    public var relatedActivityCategory: ActivityCategory? {
        get { relatedActivityCategoryRaw.flatMap(ActivityCategory.init(rawValue:)) }
        set { relatedActivityCategoryRaw = newValue?.rawValue }
    }
}
