import SwiftUI

struct SampleDataBadge: View {
    var body: some View {
        // Not a Label: lists stretch the gap between a Label's icon and title.
        HStack(spacing: Space.xs) {
            Image(systemName: "sparkles")
            Text("Sample")
        }
        .font(.caption.weight(.semibold))
        .foregroundStyle(AccessTheme.sampleAccent)
        .padding(.horizontal, Space.s)
        .padding(.vertical, Space.xs)
        .background(AccessTheme.sampleSoft, in: Capsule())
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Bundled sample data")
    }
}

/// One line, so sample data stays clearly signposted without pushing the user's own content down.
struct SampleDataBanner: View {
    var onManageTapped: () -> Void

    var body: some View {
        AccessibilityAdaptiveStack(spacing: Space.s) {
            HStack(spacing: Space.s) {
                Image(systemName: "sparkles")
                    .foregroundStyle(AccessTheme.sampleAccent)
                    .accessibilityHidden(true)
                Text("Includes sample experiences")
                    .foregroundStyle(AccessTheme.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Button("Manage", action: onManageTapped)
                .fontWeight(.semibold)
                .foregroundStyle(AccessTheme.primary)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
                .accessibilityLabel("Manage sample data")
                .accessibilityHint("Opens Rehab and Privacy to keep or remove sample data.")
        }
        .font(.subheadline)
    }
}
