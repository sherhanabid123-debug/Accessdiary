import AccessDiaryCore
import SwiftUI

struct FactorChipView: View {
    let kind: FactorKind
    let label: String
    let domain: ICFEnvironmentDomain
    let dependability: SupportDependability?
    var onRemove: (() -> Void)?

    private var tint: Color {
        kind == .barrier ? AccessTheme.barrier : AccessTheme.facilitator
    }

    private var background: Color {
        kind == .barrier ? AccessTheme.barrierSoft : AccessTheme.facilitatorSoft
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: kind.symbolName)
                    .foregroundStyle(tint)
                    .font(.subheadline.weight(.semibold))
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text(label)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)

                    Text("\(kind.displayName) • \(domain.displayName)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 4)

                if let onRemove {
                    Button(action: onRemove) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.body)
                            .foregroundStyle(.secondary)
                            .frame(minWidth: 36, minHeight: 36)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Remove \(label)")
                }
            }

            if kind == .facilitator, let dependability {
                DependabilityBadge(dependability: dependability, compact: false)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(background, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(tint.opacity(0.18), lineWidth: 1)
        )
        .accessibilityElement(children: onRemove == nil ? .combine : .contain)
    }
}
