import Foundation
import SwiftData

@Model
public final class Place {
    public var id: UUID = UUID()
    public var name: String = ""
    public var categoryRaw: String = PlaceCategory.other.rawValue
    public var notes: String = ""
    public var latitude: Double?
    public var longitude: Double?
    public var isSampleData: Bool = false
    public var createdAt: Date = Date()
    public var updatedAt: Date = Date()

    @Relationship(deleteRule: .cascade, inverse: \Visit.place)
    public var visits: [Visit] = []

    @Relationship(deleteRule: .nullify, inverse: \FunctionalGoal.relatedPlace)
    public var goals: [FunctionalGoal] = []

    public init(
        id: UUID = UUID(),
        name: String,
        category: PlaceCategory = .other,
        notes: String = "",
        latitude: Double? = nil,
        longitude: Double? = nil,
        isSampleData: Bool = false,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.categoryRaw = category.rawValue
        self.notes = notes
        self.latitude = latitude
        self.longitude = longitude
        self.isSampleData = isSampleData
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    public var category: PlaceCategory {
        get { PlaceCategory(rawValue: categoryRaw) ?? .other }
        set { categoryRaw = newValue.rawValue }
    }

    public var sortedVisitsNewestFirst: [Visit] {
        visits.sorted { $0.visitedAt > $1.visitedAt }
    }

    /// True for places the user created, and for sample places where they recorded their own visit.
    public var hasPersonalContent: Bool {
        !isSampleData || visits.contains { !$0.isSampleData }
    }

    public var lastVisitedAt: Date? {
        sortedVisitsNewestFirst.first?.visitedAt
    }
}
