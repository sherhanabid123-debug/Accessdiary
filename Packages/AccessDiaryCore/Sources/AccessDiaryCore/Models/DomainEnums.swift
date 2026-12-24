import Foundation

/// High-level category for a personally saved place.
public enum PlaceCategory: String, CaseIterable, Codable, Sendable, Identifiable {
    case healthcare
    case shopping
    case transit
    case education
    case dining
    case workplace
    case park
    case publicBuilding
    case home
    case other

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .healthcare: return "Healthcare & Rehab"
        case .shopping: return "Shopping & Errands"
        case .transit: return "Public Transit"
        case .education: return "School & University"
        case .dining: return "Café & Restaurant"
        case .workplace: return "Workplace"
        case .park: return "Park & Outdoors"
        case .publicBuilding: return "Civic & Public Building"
        case .home: return "Home & Private"
        case .other: return "Other Place"
        }
    }

    public var symbolName: String {
        switch self {
        case .healthcare: return "cross.case.fill"
        case .shopping: return "bag.fill"
        case .transit: return "tram.fill"
        case .education: return "graduationcap.fill"
        case .dining: return "cup.and.saucer.fill"
        case .workplace: return "briefcase.fill"
        case .park: return "tree.fill"
        case .publicBuilding: return "building.columns.fill"
        case .home: return "house.fill"
        case .other: return "mappin.circle.fill"
        }
    }
}

/// Ordered stage within a multi-part journey.
public enum JourneyStage: String, CaseIterable, Codable, Sendable, Identifiable {
    case parking
    case pathway
    case entrance
    case interior
    case activityArea
    case restArea
    case exit
    case general

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .parking: return "Parking & Drop-Off"
        case .pathway: return "Path to the Entrance"
        case .entrance: return "Entrance"
        case .interior: return "Inside"
        case .activityArea: return "Activity Area"
        case .restArea: return "Rest Area"
        case .exit: return "Exit"
        case .general: return "One Moment"
        }
    }

    public var symbolName: String {
        switch self {
        case .parking: return "car.fill"
        case .pathway: return "figure.walk"
        case .entrance: return "door.left.hand.open"
        case .interior: return "arrow.left.and.right"
        case .activityArea: return "star.circle.fill"
        case .restArea: return "chair.lounge.fill"
        case .exit: return "rectangle.portrait.and.arrow.right"
        case .general: return "bookmark.fill"
        }
    }
}

/// Common everyday activity groups for cross-visit comparison and pattern summaries.
public enum ActivityCategory: String, CaseIterable, Codable, Sendable, Identifiable {
    case enteringBuilding
    case stairsAndSteps
    case walkingDistance
    case doorsAndHardware
    case seatingAndRest
    case publicTransit
    case sensoryEnvironment
    case reachingAndCarrying
    case other

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .enteringBuilding: return "Entering or Exiting"
        case .stairsAndSteps: return "Stairs & Steps"
        case .walkingDistance: return "Walking Distance"
        case .doorsAndHardware: return "Doors & Hardware"
        case .seatingAndRest: return "Finding Rest & Seating"
        case .publicTransit: return "Using Public Transit"
        case .sensoryEnvironment: return "Sensory Navigation"
        case .reachingAndCarrying: return "Reaching & Carrying"
        case .other: return "Other Activity"
        }
    }

    public var symbolName: String {
        switch self {
        case .enteringBuilding: return "door.left.hand.open"
        case .stairsAndSteps: return "stairs"
        case .walkingDistance: return "figure.walk.motion"
        case .doorsAndHardware: return "hand.raised.fill"
        case .seatingAndRest: return "chair.fill"
        case .publicTransit: return "bus.fill"
        case .sensoryEnvironment: return "ear.and.waveform"
        case .reachingAndCarrying: return "shippingbox.fill"
        case .other: return "sparkles"
        }
    }
}

/// Distinguishes completing an activity from independent or repeatable access.
public enum EncounterOutcome: String, CaseIterable, Codable, Sendable, Identifiable {
    case completedIndependently
    case completedWithDeviceOrFeature
    case completedWithHumanSupport
    case adaptedAlternative
    case didNotComplete
    /// The person didn't say. Never treat this as completed.
    case notRecorded

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .completedIndependently: return "Done Independently"
        case .completedWithDeviceOrFeature: return "Done With a Device or Feature"
        case .completedWithHumanSupport: return "Done With Someone's Help"
        case .adaptedAlternative: return "Done Another Way"
        case .didNotComplete: return "Couldn't Be Done"
        case .notRecorded: return "Outcome Not Recorded"
        }
    }

    public var shortLabel: String {
        switch self {
        case .completedIndependently: return "Independently"
        case .completedWithDeviceOrFeature: return "Device or Feature"
        case .completedWithHumanSupport: return "Someone's Help"
        case .adaptedAlternative: return "Another Way"
        case .didNotComplete: return "Couldn't Be Done"
        case .notRecorded: return "Outcome Not Recorded"
        }
    }

    public var symbolName: String {
        switch self {
        case .completedIndependently: return "checkmark.circle.fill"
        case .completedWithDeviceOrFeature: return "figure.roll"
        case .completedWithHumanSupport: return "person.2.fill"
        case .adaptedAlternative: return "arrow.triangle.branch"
        case .didNotComplete: return "xmark.octagon.fill"
        case .notRecorded: return "questionmark.circle"
        }
    }

    public var requiresDependabilityAttention: Bool {
        self == .completedWithHumanSupport || self == .didNotComplete
    }
}

/// Whether an environmental factor hindered or supported the activity.
public enum FactorKind: String, CaseIterable, Codable, Sendable, Identifiable {
    case barrier
    case facilitator

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .barrier: return "Barrier"
        case .facilitator: return "Facilitator"
        }
    }

    public var symbolName: String {
        switch self {
        case .barrier: return "exclamationmark.triangle.fill"
        case .facilitator: return "hand.thumbsup.fill"
        }
    }
}

/// ICF-informed everyday environmental factor domains (non-diagnostic).
public enum ICFEnvironmentDomain: String, CaseIterable, Codable, Sendable, Identifiable {
    case physicalAccess
    case distanceEndurance
    case doorsHardware
    case seatingRest
    case sensoryEnvironment
    case humanSupport
    case assistiveEquipment
    case wayfinding

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .physicalAccess: return "Steps, Ramps & Surfaces"
        case .distanceEndurance: return "Distance & Endurance"
        case .doorsHardware: return "Doors & Controls"
        case .seatingRest: return "Seating & Rest"
        case .sensoryEnvironment: return "Noise, Light & Crowds"
        case .humanSupport: return "Human Assistance"
        case .assistiveEquipment: return "Mobility & Assistive Gear"
        case .wayfinding: return "Signage & Layout"
        }
    }

    public var symbolName: String {
        switch self {
        case .physicalAccess: return "stairs"
        case .distanceEndurance: return "figure.walk"
        case .doorsHardware: return "door.right.hand.closed"
        case .seatingRest: return "chair.lounge"
        case .sensoryEnvironment: return "speaker.wave.2.fill"
        case .humanSupport: return "person.2.circle.fill"
        case .assistiveEquipment: return "wrench.and.screwdriver.fill"
        case .wayfinding: return "signpost.right.fill"
        }
    }
}

/// Origin of a facilitator or support strategy.
public enum SupportSource: String, CaseIterable, Codable, Sendable, Identifiable {
    case fixedFeature
    case movableFeature
    case assistiveDevice
    case staffAssistance
    case passerbyAssistance
    case personalStrategy

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .fixedFeature: return "Fixed Building Feature"
        case .movableFeature: return "Shared or Movable Feature"
        case .assistiveDevice: return "Personal Assistive Device"
        case .staffAssistance: return "Staff or Security Assistance"
        case .passerbyAssistance: return "Passerby or Companion Help"
        case .personalStrategy: return "Personal Pacing or Route"
        }
    }

    /// Suggested default dependability for low-friction entry.
    public var defaultDependability: SupportDependability {
        switch self {
        case .fixedFeature, .assistiveDevice, .personalStrategy:
            return .predictable
        case .movableFeature:
            return .variable
        case .staffAssistance, .passerbyAssistance:
            return .uncertain
        }
    }
}

/// How reliably a facilitator can be expected on a return visit.
public enum SupportDependability: String, CaseIterable, Codable, Sendable, Identifiable {
    case predictable
    case variable
    case uncertain

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .predictable: return "Usually There"
        case .variable: return "Availability Varies"
        case .uncertain: return "May Not Be There"
        }
    }

    public var shortLabel: String {
        switch self {
        case .predictable: return "Usually There"
        case .variable: return "May Vary"
        case .uncertain: return "May Not Be There"
        }
    }

    public var guidanceNote: String {
        switch self {
        case .predictable:
            return "Fixed feature or personal equipment, though current condition is not verified."
        case .variable:
            return "Useful when available, but may be occupied, moved, or out of service."
        case .uncertain:
            return "Relied on another person or temporary help that may not be present next time."
        }
    }

    public var symbolName: String {
        switch self {
        case .predictable: return "checkmark.shield.fill"
        case .variable: return "clock.badge.questionmark"
        case .uncertain: return "exclamationmark.bubble.fill"
        }
    }
}

/// Self-reported energy or fatigue context during a visit (non-clinical).
public enum EnergyContext: String, CaseIterable, Codable, Sendable, Identifiable {
    case unspecified
    case rested
    case moderateFatigue
    case highFatigue

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .unspecified: return "Not Noted"
        case .rested: return "Well Rested"
        case .moderateFatigue: return "Moderate Fatigue"
        case .highFatigue: return "High Fatigue"
        }
    }

    public var symbolName: String {
        switch self {
        case .unspecified: return "minus.circle"
        case .rested: return "battery.100percent"
        case .moderateFatigue: return "battery.50percent"
        case .highFatigue: return "battery.25percent"
        }
    }
}

/// Status for personally meaningful functional goals.
public enum GoalStatus: String, CaseIterable, Codable, Sendable, Identifiable {
    case active
    case achieved
    case paused

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .active: return "In Progress"
        case .achieved: return "Achieved"
        case .paused: return "Paused"
        }
    }

    public var symbolName: String {
        switch self {
        case .active: return "target"
        case .achieved: return "checkmark.seal.fill"
        case .paused: return "pause.circle.fill"
        }
    }
}
