import AccessDiaryCore
import SwiftUI

struct DependabilityBadge: View {
    let dependability: SupportDependability
    var compact: Bool = false

    private var tint: Color {
        switch dependability {
        case .predictable: return AccessTheme.facilitator
        case .variable: return AccessTheme.variable
        case .uncertain: return AccessTheme.uncertain
        }
    }

    private var background: Color {
        switch dependability {
        case .predictable: return AccessTheme.facilitatorSoft
        case .variable: return AccessTheme.variableSoft
        case .uncertain: return AccessTheme.uncertainSoft
        }
    }

    var body: some View {
        Label {
            Text(compact ? dependability.shortLabel : dependability.displayName)
                .font(.caption.weight(.semibold))
        } icon: {
            Image(systemName: dependability.symbolName)
                .font(.caption.weight(.semibold))
        }
        .labelStyle(CompactLabelStyle())
        .foregroundStyle(tint)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(background, in: AccessTheme.badgeShape)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Support dependability: \(dependability.displayName)")
        .accessibilityHint(dependability.guidanceNote)
    }
}
