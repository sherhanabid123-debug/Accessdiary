import SwiftUI

struct SampleDataBadge: View {
    var body: some View {
        Label("Sample", systemImage: "sparkles")
            .font(.caption2.weight(.semibold))
            .foregroundStyle(AccessTheme.sampleAccent)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(AccessTheme.sampleSoft, in: Capsule())
            .accessibilityLabel("Bundled sample data")
    }
}

struct SampleDataBanner: View {
    var onManageTapped: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "sparkles.rectangle.stack.fill")
                .font(.title3)
                .foregroundStyle(AccessTheme.sampleAccent)
                .padding(.top, 1)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 4) {
                Text("Exploring with Sample Experiences")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)

                Text("Explore sample entries to see how Journey Replay, Before You Go, and Visit Comparison work offline.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineSpacing(1.5)
                    .fixedSize(horizontal: false, vertical: true)

                Button("Manage Sample Data", action: onManageTapped)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AccessTheme.primary)
                    .padding(.top, 2)
                    .frame(minHeight: 36, alignment: .leading)
                    .contentShape(Rectangle())
                    .accessibilityHint("Opens Rehab and Privacy to keep or remove sample data.")
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            AccessTheme.sampleBannerBackground,
            in: RoundedRectangle(cornerRadius: AccessTheme.cardCornerRadius, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: AccessTheme.cardCornerRadius, style: .continuous)
                .strokeBorder(Color(.separator).opacity(0.24), lineWidth: 1)
        )
    }
}
