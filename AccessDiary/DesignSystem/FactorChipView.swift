import AccessDiaryCore
import SwiftUI

struct FactorChipView: View {
    let kind: FactorKind
    let label: String
    let domain: ICFEnvironmentDomain
    let dependability: SupportDependability?
    var detail: String = ""
    var onEdit: (() -> Void)?
    var onRemove: (() -> Void)?

    private var tint: Color {
        kind == .barrier ? AccessTheme.barrier : AccessTheme.facilitator
    }

    private var background: Color {
        kind == .barrier ? AccessTheme.barrierSoft : AccessTheme.facilitatorSoft
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            HStack(alignment: .top, spacing: Space.s) {
                Image(systemName: kind.symbolName)
                    .foregroundStyle(tint)
                    .font(.subheadline.weight(.semibold))
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: Space.xxs) {
                    Text(label)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)

                    Text(domain.displayName)
                        .font(.footnote)
                        .foregroundStyle(AccessTheme.secondaryText)
                        .accessibilityLabel("\(kind == .barrier ? "Difficult" : "Helped"), \(domain.displayName)")

                    if !detail.isEmpty {
                        Text(detail)
                            .font(.footnote)
                            .foregroundStyle(.primary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                Spacer(minLength: 4)

                if let onRemove {
                    Button(action: onRemove) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.body)
                            .foregroundStyle(AccessTheme.secondaryText)
                            .frame(minWidth: 44, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Remove \(label)")
                }
            }

            // Left out when empty, or it would still add space to the card.
            if (kind == .facilitator && dependability != nil) || onEdit != nil {
                AccessibilityAdaptiveStack(spacing: Space.s) {
                    if kind == .facilitator, let dependability {
                        DependabilityBadge(dependability: dependability, compact: false)
                    }
                    if let onEdit {
                        Button(action: onEdit) {
                            Text("Edit")
                                .font(.subheadline)
                                .foregroundStyle(AccessTheme.primary)
                                .frame(minWidth: 44, maxWidth: .infinity, minHeight: 44, alignment: .leading)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Edit \(label)")
                    }
                }
            }
        }
        .padding(Space.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(background, in: RoundedRectangle(cornerRadius: AccessTheme.innerCornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: AccessTheme.innerCornerRadius, style: .continuous)
                .strokeBorder(tint.opacity(0.18), lineWidth: 1)
        )
        .accessibilityElement(children: onRemove == nil ? .combine : .contain)
    }
}
