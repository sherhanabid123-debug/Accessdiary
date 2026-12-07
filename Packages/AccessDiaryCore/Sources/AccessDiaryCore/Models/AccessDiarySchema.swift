import Foundation
import SwiftData

/// Canonical SwiftData schema and container builders for AccessDiary.
public enum AccessDiarySchema {
    public static let models: [any PersistentModel.Type] = [
        Place.self,
        Visit.self,
        Encounter.self,
        EnvironmentFactor.self,
        PhotoEvidence.self,
        FunctionalGoal.self
    ]

    public static func makeContainer(inMemory: Bool = false) throws -> ModelContainer {
        let schema = Schema(models)
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: inMemory)
        return try ModelContainer(for: schema, configurations: [configuration])
    }
}
