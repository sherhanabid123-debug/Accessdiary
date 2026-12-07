import AccessDiaryCore
import SwiftUI

struct VisitComparisonView: View {
    let place: Place

    @State private var firstVisitID: UUID?
    @State private var secondVisitID: UUID?

    private var sortedVisits: [Visit] {
        place.sortedVisitsNewestFirst
    }

    private var comparison: VisitComparison? {
        guard let first = sortedVisits.first(where: { $0.id == firstVisitID }),
              let second = sortedVisits.first(where: { $0.id == secondVisitID }),
              first.id != second.id else {
            return nil
        }
        return VisitComparisonEngine.compare(first, second)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if sortedVisits.count < 2 {
                    ContentUnavailableView(
                        "Need Two Visits to Compare",
                        systemImage: "arrow.left.arrow.right.circle",
                        description: Text("Record at least two visits to \(place.name) to compare what changed across occasions.")
                    )
                } else {
                    visitSelectorsCard

                    if let comparison {
                        interpretationCard(comparison.interpretationNote)
                        contextShiftCard(comparison)
                        keyObservationsCard(comparison)
                        stageComparisonsSection(comparison)
                    }
                }
            }
            .padding()
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Compare Visits")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            if firstVisitID == nil && sortedVisits.count >= 2 {
                firstVisitID = sortedVisits.last?.id
                secondVisitID = sortedVisits.first?.id
            }
        }
    }

    private var visitSelectorsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Select Visits to Compare")
                .font(.headline)

            Picker("Visit A", selection: $firstVisitID) {
                ForEach(sortedVisits) { visit in
                    Text("\(visit.title) (\(visit.visitedAt.formatted(date: .abbreviated, time: .omitted)))")
                        .tag(Optional(visit.id))
                }
            }
            .pickerStyle(.menu)

            Picker("Visit B", selection: $secondVisitID) {
                ForEach(sortedVisits) { visit in
                    Text("\(visit.title) (\(visit.visitedAt.formatted(date: .abbreviated, time: .omitted)))")
                        .tag(Optional(visit.id))
                }
            }
            .pickerStyle(.menu)

            if firstVisitID == secondVisitID {
                Text("Choose two different visits to see differences.")
                    .font(.caption)
                    .foregroundStyle(AccessTheme.uncertain)
            }
        }
        .accessCard()
    }

    private func interpretationCard(_ note: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "info.circle.fill")
                .foregroundStyle(AccessTheme.primary)
                .accessibilityHidden(true)
            Text(note)
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessCard(background: AccessTheme.primarySoft, border: AccessTheme.primary.opacity(0.25))
    }

    private func contextShiftCard(_ comparison: VisitComparison) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Context Across Both Visits")
                .font(.headline)

            AccessibilityAdaptiveStack(spacing: 12) {
                visitMiniSummary(label: "Earlier", snapshot: comparison.earlier)
                visitMiniSummary(label: "Later", snapshot: comparison.later)
            }

            if !comparison.contextChanges.isEmpty {
                Divider()
                ForEach(comparison.contextChanges, id: \.self) { change in
                    Label(change, systemImage: "arrow.triangle.2.circlepath")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .accessCard()
    }

    private func visitMiniSummary(label: String, snapshot: VisitSummarySnapshot) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label.uppercased())
                .font(.caption2.weight(.bold))
                .foregroundStyle(AccessTheme.primary)
            Text(snapshot.title)
                .font(.subheadline.weight(.semibold))
            Text(snapshot.visitedAt.formatted(date: .abbreviated, time: .omitted))
                .font(.caption)
                .foregroundStyle(.secondary)
            if !snapshot.mobilityAidSummary.isEmpty {
                Text(snapshot.mobilityAidSummary)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Text("Energy: \(snapshot.energyContext.displayName)")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func keyObservationsCard(_ comparison: VisitComparison) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Key Differences Observed")
                .font(.headline)
            ForEach(comparison.keyObservations, id: \.self) { item in
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "sparkles")
                        .foregroundStyle(AccessTheme.primary)
                        .font(.caption)
                        .padding(.top, 3)
                        .accessibilityHidden(true)
                    Text(item)
                        .font(.subheadline)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .accessCard()
    }

    private func stageComparisonsSection(_ comparison: VisitComparison) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Stage-by-Stage Breakdown")
                .font(.headline)

            ForEach(comparison.stageComparisons) { stageComp in
                VStack(alignment: .leading, spacing: 10) {
                    Label(stageComp.stage.displayName, systemImage: stageComp.stage.symbolName)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(AccessTheme.primary)

                    Text(stageComp.changeSummary)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)

                    AccessibilityAdaptiveStack(spacing: 12, verticalAlignment: .top) {
                        stageColumn(
                            heading: "Earlier",
                            activity: stageComp.earlierActivity,
                            outcome: stageComp.earlierOutcome,
                            barriers: stageComp.earlierBarriers,
                            facilitators: stageComp.earlierFacilitators
                        )
                        stageColumn(
                            heading: "Later",
                            activity: stageComp.laterActivity,
                            outcome: stageComp.laterOutcome,
                            barriers: stageComp.laterBarriers,
                            facilitators: stageComp.laterFacilitators
                        )
                    }
                }
                .accessCard()
            }
        }
    }

    private func stageColumn(
        heading: String,
        activity: String?,
        outcome: EncounterOutcome?,
        barriers: [String],
        facilitators: [String]
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(heading)
                .font(.caption.weight(.bold))
                .foregroundStyle(.secondary)

            if let activity {
                Text(activity)
                    .font(.caption.weight(.semibold))
                if let outcome {
                    Text(outcome.shortLabel)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(AccessTheme.primary)
                }
                if !barriers.isEmpty {
                    Text("Barriers: \(barriers.joined(separator: ", "))")
                        .font(.caption2)
                        .foregroundStyle(AccessTheme.barrier)
                }
                if !facilitators.isEmpty {
                    Text("Helped: \(facilitators.joined(separator: ", "))")
                        .font(.caption2)
                        .foregroundStyle(AccessTheme.facilitator)
                }
            } else {
                Text("Not recorded in this visit")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}
