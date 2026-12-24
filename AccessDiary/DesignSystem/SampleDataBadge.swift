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
