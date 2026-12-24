import AccessDiaryCore
import SwiftUI

struct OutcomeBadge: View {
    let outcome: EncounterOutcome

    private var tint: Color {
        switch outcome {
        case .completedIndependently: return AccessTheme.facilitator
        case .completedWithDeviceOrFeature: return AccessTheme.primary
        case .completedWithHumanSupport: return AccessTheme.uncertain
        case .adaptedAlternative: return AccessTheme.variable
        case .didNotComplete: return AccessTheme.barrier
        case .notRecorded: return AccessTheme.secondaryText
        }
    }

    private var background: Color {
        tint.opacity(0.13)
    }

    var body: some View {
        Label(outcome.displayName, systemImage: outcome.symbolName)
            .font(.caption.weight(.semibold))
            .foregroundStyle(tint)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(background, in: AccessTheme.badgeShape)
            .accessibilityLabel(outcome == .notRecorded ? outcome.displayName : "Outcome: \(outcome.displayName)")
    }
}
