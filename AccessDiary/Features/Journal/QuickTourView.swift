import SwiftUI

/// What to try first, using the sample visits.
struct QuickTourView: View {
    var body: some View {
        List {
            step(1, "Prepare for a place", "Open City General Outpatient Clinic. It shows the most dependable way in, and warns when help may not be there next time.")
            step(2, "Compare two visits", "On the same page, tap Compare Visits to see what changed between them.")
            step(3, "Retrace a visit", "In the Journal, open Afternoon Errands Journey and follow it from parking to exit.")
            step(4, "Share a summary", "In the Share tab, create a PDF for a physiotherapist, occupational therapist or carer.")
        }
        .navigationTitle("Quick Tour")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func step(_ number: Int, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Space.m) {
            Image(systemName: "\(number).circle.fill")
                .font(.title3)
                .foregroundStyle(AccessTheme.primary)
                .accessibilityLabel("Step \(number)")
            VStack(alignment: .leading, spacing: Space.xs) {
                Text(title)
                    .font(.headline)
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(AccessTheme.secondaryText)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, Space.xs)
        .accessibilityElement(children: .combine)
    }
}
