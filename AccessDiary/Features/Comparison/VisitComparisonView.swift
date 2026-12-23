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
            VStack(alignment: .leading, spacing: Space.l) {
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

    /// A menu picker indents titles that wrap, so the label is drawn here to stay in line with the card.
    private func visitMenu(_ title: String, selection: Binding<UUID?>) -> some View {
        let selected = sortedVisits.first { $0.id == selection.wrappedValue }
        return Menu {
            Picker(title, selection: selection) {
                ForEach(sortedVisits) { visit in
                    Text(menuTitle(for: visit)).tag(Optional(visit.id))
                }
            }
        } label: {
            HStack(spacing: Space.s) {
                Text(selected.map(menuTitle) ?? "Choose a visit")
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.footnote.weight(.semibold))
                    .accessibilityHidden(true)
            }
            .foregroundStyle(AccessTheme.primary)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .accessibilityLabel(title)
        .accessibilityValue(selected.map(menuTitle) ?? "None chosen")
    }

    private func menuTitle(for visit: Visit) -> String {
        "\(visit.title) (\(visit.visitedAt.formatted(date: .abbreviated, time: .omitted)))"
    }

    private var visitSelectorsCard: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            Text("Select Visits to Compare")
                .font(.headline)

            visitMenu("First visit", selection: $firstVisitID)
            visitMenu("Second visit", selection: $secondVisitID)

            if firstVisitID == secondVisitID {
                Text("Choose two different visits to see differences.")
                    .font(.footnote)
                    .foregroundStyle(AccessTheme.uncertain)
            }
        }
        .accessCard()
    }

    private func interpretationCard(_ note: String) -> some View {
        HStack(alignment: .top, spacing: Space.m) {
            Image(systemName: "info.circle.fill")
                .foregroundStyle(AccessTheme.primary)
                .accessibilityHidden(true)
            Text(note)
                .font(.footnote)
                .foregroundStyle(AccessTheme.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessCard(background: AccessTheme.primarySoft, border: AccessTheme.primary.opacity(0.18))
    }

    private func contextShiftCard(_ comparison: VisitComparison) -> some View {
        VStack(alignment: .leading, spacing: Space.m) {
            Text("Context Across Both Visits")
                .font(.headline)

            AccessibilityAdaptiveStack(spacing: Space.m, verticalAlignment: .top) {
                visitMiniSummary(label: "Earlier", snapshot: comparison.earlier)
                visitMiniSummary(label: "Later", snapshot: comparison.later)
            }

            if !comparison.contextChanges.isEmpty {
                Divider()
                ForEach(comparison.contextChanges, id: \.self) { change in
                    Label(change, systemImage: "arrow.triangle.2.circlepath")
                        .font(.footnote)
                        .foregroundStyle(AccessTheme.secondaryText)
                }
            }
        }
        .accessCard()
    }

    private func visitMiniSummary(label: String, snapshot: VisitSummarySnapshot) -> some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            Text(label.uppercased())
                .font(.caption.weight(.bold))
                .foregroundStyle(AccessTheme.primary)
            Text(snapshot.title)
                .font(.subheadline.weight(.semibold))
            Text(snapshot.visitedAt.formatted(date: .abbreviated, time: .omitted))
                .font(.footnote)
                .foregroundStyle(AccessTheme.secondaryText)
            if !snapshot.mobilityAidSummary.isEmpty {
                Text(snapshot.mobilityAidSummary)
                    .font(.footnote)
                    .foregroundStyle(AccessTheme.secondaryText)
            }
            Text("Energy: \(snapshot.energyContext.displayName)")
                .font(.footnote)
                .foregroundStyle(AccessTheme.secondaryText)
        }
        .padding(Space.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: AccessTheme.innerCornerRadius, style: .continuous))
    }

    private func keyObservationsCard(_ comparison: VisitComparison) -> some View {
        VStack(alignment: .leading, spacing: Space.s) {
            Text("Key Differences Observed")
                .font(.headline)
            ForEach(comparison.keyObservations, id: \.self) { item in
                HStack(alignment: .top, spacing: Space.s) {
                    Image(systemName: "sparkles")
                        .foregroundStyle(AccessTheme.primary)
                        .font(.footnote)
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
        VStack(alignment: .leading, spacing: Space.m) {
            Text("Stage-by-Stage Breakdown")
                .font(.headline)

            ForEach(comparison.stageComparisons) { stageComp in
                VStack(alignment: .leading, spacing: Space.m) {
                    Label(stageComp.stage.displayName, systemImage: stageComp.stage.symbolName)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(AccessTheme.primary)

                    Text(stageComp.changeSummary)
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(AccessTheme.secondaryText)

                    AccessibilityAdaptiveStack(spacing: Space.m, verticalAlignment: .top) {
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
        VStack(alignment: .leading, spacing: Space.s) {
            Text(heading)
                .font(.footnote.weight(.bold))
                .foregroundStyle(AccessTheme.secondaryText)

            if let activity {
                Text(activity)
                    .font(.footnote.weight(.semibold))
                if let outcome {
                    Text(outcome.shortLabel)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AccessTheme.primary)
                }
                if !barriers.isEmpty {
                    Text("Barriers: \(barriers.joined(separator: ", "))")
                        .font(.caption)
                        .foregroundStyle(AccessTheme.barrier)
                }
                if !facilitators.isEmpty {
                    Text("Helped: \(facilitators.joined(separator: ", "))")
                        .font(.caption)
                        .foregroundStyle(AccessTheme.facilitator)
                }
            } else {
                Text("Not recorded in this visit")
                    .font(.caption)
                    .foregroundStyle(AccessTheme.secondaryText)
            }
        }
        .padding(Space.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: AccessTheme.innerCornerRadius, style: .continuous))
    }
}
