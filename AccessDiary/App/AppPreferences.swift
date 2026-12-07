import Observation
import SwiftUI

enum DefaultCaptureMode: String, CaseIterable, Identifiable {
    case quick
    case journey

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .quick: return "Quick Single Moment"
        case .journey: return "Multi-Stage Journey"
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

    init() {
        let defaults = UserDefaults.standard
        if defaults.object(forKey: "ad.hapticsEnabled") == nil {
            self.hapticsEnabled = true
        } else {
            self.hapticsEnabled = defaults.bool(forKey: "ad.hapticsEnabled")
        }
        let rawMode = defaults.string(forKey: "ad.defaultCaptureMode") ?? DefaultCaptureMode.quick.rawValue
        self.defaultCaptureMode = DefaultCaptureMode(rawValue: rawMode) ?? .quick
        self.defaultMobilityContext = defaults.string(forKey: "ad.defaultMobilityContext") ?? ""
    }
}
