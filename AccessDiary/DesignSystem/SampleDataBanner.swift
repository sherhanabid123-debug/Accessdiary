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
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "sparkles.rectangle.stack.fill")
                    .font(.title3)
                    .foregroundStyle(AccessTheme.sampleAccent)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 4) {
                    Text("Exploring with Sample Experiences")
                        .font(.subheadline.weight(.semibold))
                    Text("Sample entries show how Before You Go, Journey Replay, and Visit Comparison work offline. You can record your own entries anytime or clear sample data in Rehab & Privacy.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Button("Manage Sample Data", action: onManageTapped)
                .font(.caption.weight(.semibold))
                .foregroundStyle(AccessTheme.sampleAccent)
                .frame(minHeight: 36)
        }
        .accessCard(
            background: AccessTheme.sampleSoft,
            border: AccessTheme.sampleAccent.opacity(0.28)
        )
    }
}
