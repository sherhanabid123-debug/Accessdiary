import Observation
import SwiftUI

enum DefaultCaptureMode: String, CaseIterable, Identifiable {
    case quick
    case journey

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .quick: return "One Moment"
        case .journey: return "Whole Visit"
        }
    }
}

@MainActor
@Observable
final class AppPreferences {
    var hapticsEnabled: Bool {
        didSet { UserDefaults.standard.set(hapticsEnabled, forKey: "ad.hapticsEnabled") }
    }

    var defaultCaptureMode: DefaultCaptureMode {
        didSet { UserDefaults.standard.set(defaultCaptureMode.rawValue, forKey: "ad.defaultCaptureMode") }
    }

    var defaultMobilityContext: String {
        didSet { UserDefaults.standard.set(defaultMobilityContext, forKey: "ad.defaultMobilityContext") }
    }

    /// The guided story opens by itself only once.
    var hasSeenStory: Bool {
        didSet { UserDefaults.standard.set(hasSeenStory, forKey: "ad.hasSeenStory") }
    }

    init() {
        let defaults = UserDefaults.standard
        if defaults.object(forKey: "ad.hapticsEnabled") == nil {
            self.hapticsEnabled = true
        } else {
            self.hapticsEnabled = defaults.bool(forKey: "ad.hapticsEnabled")
        }
        self.hasSeenStory = defaults.bool(forKey: "ad.hasSeenStory")
        let rawMode = defaults.string(forKey: "ad.defaultCaptureMode") ?? DefaultCaptureMode.quick.rawValue
        self.defaultCaptureMode = DefaultCaptureMode(rawValue: rawMode) ?? .quick
        self.defaultMobilityContext = defaults.string(forKey: "ad.defaultMobilityContext") ?? ""
    }
}
