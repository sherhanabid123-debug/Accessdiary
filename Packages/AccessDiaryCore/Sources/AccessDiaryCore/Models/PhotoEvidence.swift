import Foundation
import SwiftData

@Model
public final class PhotoEvidence {
    public var id: UUID = UUID()
    public var encounter: Encounter?
    @Attribute(.externalStorage) public var imageData: Data = Data()
    public var caption: String = ""
    public var accessibilityDescription: String = ""
    public var capturedAt: Date = Date()

    public init(
        id: UUID = UUID(),
        encounter: Encounter? = nil,
        imageData: Data,
        caption: String = "",
        accessibilityDescription: String = "",
        capturedAt: Date = Date()
    ) {
        self.id = id
        self.encounter = encounter
        self.imageData = imageData
        self.caption = caption
        self.accessibilityDescription = accessibilityDescription
        self.capturedAt = capturedAt
    }
}
