import AccessDiaryCore
import SwiftUI

/// Two recorded visits, lined up stage by stage.
struct VisitComparisonView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let place: Place

    @State private var firstVisitID: UUID?
    @State private var secondVisitID: UUID?

    private var visits: [Visit] {
        place.sortedVisitsNewestFirst
    }

    private var comparison: VisitComparison? {
        guard let first = visits.first(where: { $0.id == firstVisitID }),
              let second = visits.first(where: { $0.id == secondVisitID }),
              first.id != second.id else {
            return nil
        }
        return VisitComparisonEngine.compare(first, second)
    }

    var body: some View {
        RecordPage(record: place) { comparisonContent }
    }

    private var comparisonContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.xl) {
                if visits.count < 2 {
                    ContentUnavailableView(
                        "Need Two Visits to Compare",
                        systemImage: "arrow.left.arrow.right.circle",
                        description: Text("Record at least two visits to \(place.name) to compare what changed.")
                    )
                } else if let comparison {
                    visitsCard(comparison)
                    changesCard(comparison)
                    stagesSection(comparison)
                }
            }
            .padding(Space.l)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Compare Visits")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear(perform: chooseVisits)
    }

    /// Starts with the oldest and newest visit that are worth comparing: the user's own before samples,
    /// and full journeys before single moments, which rarely share a stage.
    private func chooseVisits() {
        guard comparison == nil else { return }
        let personal = visits.filter { !$0.isSampleData }
        let samples = visits.filter(\.isSampleData)
        func journeys(_ visits: [Visit]) -> [Visit] { visits.filter { $0.encounters.count > 1 } }

        let choices = [journeys(personal), personal, journeys(samples), samples, visits].first { $0.count >= 2 }
        firstVisitID = choices?.last?.id
        secondVisitID = choices?.first?.id
    }

    /// Replaces one side. Choosing the visit already on the other side leaves both as they were.
    private func replace(_ current: UUID, with new: UUID) {
        guard new != firstVisitID, new != secondVisitID else { return }
        withAnimation(reduceMotion ? nil : AccessTheme.motion) {
            if firstVisitID == current {
                firstVisitID = new
            } else {
                secondVisitID = new
            }
        }
    }

    // MARK: - The two visits

    private func visitsCard(_ comparison: VisitComparison) -> some View {
        AccessibilityAdaptiveStack(spacing: Space.l, verticalAlignment: .top) {
            visitColumn("Earlier", comparison.earlier, other: comparison.later)
            Divider()
            visitColumn("Later", comparison.later, other: comparison.earlier)
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessCard()
    }

    private func visitColumn(_ side: String, _ snapshot: VisitSummarySnapshot, other: VisitSummarySnapshot) -> some View {
        VStack(alignment: .leading, spacing: Space.s) {
            Text(side)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(AccessTheme.secondaryText)

            // With only two visits there is nothing else to choose.
            if visits.count > 2 {
                visitMenu(side, snapshot, other: other)
            } else {
                Text(snapshot.title)
                    .font(.headline)
                    .fixedSize(horizontal: false, vertical: true)
            }

            VStack(alignment: .leading, spacing: Space.xs) {
                Text(snapshot.visitedAt.formatted(date: .abbreviated, time: .omitted))
                if !snapshot.mobilityAidSummary.isEmpty {
                    Text(snapshot.mobilityAidSummary)
                }
                if snapshot.energyContext != .unspecified {
                    Text(snapshot.energyContext.displayName)
                }
                if !snapshot.contextNote.isEmpty {
                    Text(snapshot.contextNote)
                }
            }
            .font(.footnote)
            .foregroundStyle(AccessTheme.secondaryText)
            .fixedSize(horizontal: false, vertical: true)

            if snapshot.isSample {
                SampleDataBadge()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func visitMenu(_ side: String, _ snapshot: VisitSummarySnapshot, other: VisitSummarySnapshot) -> some View {
        Menu {
            Picker("\(side) visit", selection: Binding(
                get: { snapshot.visitID },
                set: { replace(snapshot.visitID, with: $0) }
            )) {
                ForEach(visits.filter { $0.id != other.visitID }) { visit in
                    Text(menuTitle(for: visit)).tag(visit.id)
                }
            }
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: Space.s) {
                Text(snapshot.title)
                    .font(.headline)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.footnote.weight(.semibold))
                    .accessibilityHidden(true)
            }
            .foregroundStyle(AccessTheme.primary)
            .frame(minHeight: 44, alignment: .top)
            .contentShape(Rectangle())
        }
        .accessibilityLabel("\(side) visit")
        .accessibilityValue(snapshot.title)
        .accessibilityHint("Chooses a different visit.")
    }

    private func menuTitle(for visit: Visit) -> String {
        let date = visit.visitedAt.formatted(date: .abbreviated, time: .omitted)
        return "\(visit.title) (\(date))\(visit.isSampleData ? " • Sample" : "")"
    }

    // MARK: - What changed

    private func changesCard(_ comparison: VisitComparison) -> some View {
        VStack(alignment: .leading, spacing: Space.m) {
            Text("What Changed")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            Text(comparison.headline)
                .font(.subheadline)
                .lineSpacing(Space.xs)
            Text(comparison.interpretationNote)
                .font(.footnote)
                .foregroundStyle(AccessTheme.secondaryText)
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessCard()
    }

    // MARK: - Stage by stage

    private func stagesSection(_ comparison: VisitComparison) -> some View {
        VStack(alignment: .leading, spacing: Space.m) {
            Text("Stage by Stage")
                .font(.title3.bold())
                .accessibilityAddTraits(.isHeader)
            ForEach(comparison.stages) { StageComparisonCard(comparison: $0) }
        }
    }
}

private struct StageComparisonCard: View {
    let comparison: StageComparison

    var body: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            VStack(alignment: .leading, spacing: Space.xs) {
                Label(comparison.stage.displayName, systemImage: comparison.stage.symbolName)
                    .labelStyle(CompactLabelStyle())
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
                RecordedLine(comparison.change.summary, symbol: style.symbol, color: style.color, tintsText: true)
                    .font(.subheadline.weight(.medium))
                    .accessibilityElement(children: .combine)
            }

            AccessibilityAdaptiveStack(spacing: Space.s, verticalAlignment: .top) {
                column("Earlier", comparison.earlier)
                column("Later", comparison.later)
            }
            // Both boxes take the height of the taller one, so they read as a pair.
            .fixedSize(horizontal: false, vertical: true)
        }
        .accessCard()
    }

    private var style: (symbol: String, color: Color) {
        switch comparison.change {
        case .completedOnlyLater: return ("checkmark.circle.fill", AccessTheme.facilitator)
        case .moreDependable: return ("arrow.up.circle.fill", AccessTheme.facilitator)
        case .lessDependable: return ("arrow.down.circle.fill", AccessTheme.uncertain)
        case .completedOnlyEarlier, .completedOnNeither: return ("xmark.octagon.fill", AccessTheme.barrier)
        case .similarSupport, .sameRecord: return ("equal.circle.fill", AccessTheme.secondaryText)
        case .notEnoughRecorded, .differentActivities: return ("questionmark.circle", AccessTheme.secondaryText)
        case .earlierOnly, .laterOnly: return ("circle.lefthalf.filled", AccessTheme.secondaryText)
        }
    }

    private func column(_ side: String, _ records: [RouteStage]) -> some View {
        VStack(alignment: .leading, spacing: Space.s) {
            Text(side)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(AccessTheme.secondaryText)
            if records.isEmpty {
                Text("Not recorded")
                    .font(.footnote)
                    .foregroundStyle(AccessTheme.secondaryText)
            }
            ForEach(Array(records.enumerated()), id: \.element.id) { index, record in
                if index > 0 { Divider() }
                recordView(record)
            }
        }
        .padding(Space.m)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: AccessTheme.innerCornerRadius, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spokenText(side, records))
    }

    private func recordView(_ record: RouteStage) -> some View {
        VStack(alignment: .leading, spacing: Space.s) {
            Text(record.activity)
                .font(.subheadline.weight(.semibold))
                .fixedSize(horizontal: false, vertical: true)
            RecordedLine(
                record.outcome.shortLabel,
                symbol: record.outcome.symbolName,
                color: record.support == .blocked ? AccessTheme.barrier : AccessTheme.secondaryText
            )
            ForEach(record.helpers) { helper in
                RecordedLine(helper.label, symbol: FactorKind.facilitator.symbolName, color: AccessTheme.facilitator)
                if helper.dependability != .predictable {
                    RecordedLine(
                        helper.dependability.displayName,
                        symbol: helper.dependability.symbolName,
                        color: helper.dependability == .uncertain ? AccessTheme.uncertain : AccessTheme.variable,
                        tintsText: true
                    )
                }
            }
            // The outcome line above already says when the outcome is missing.
            if let gap = record.gap, gap != .outcome {
                RecordedLine(gap.message, symbol: "info.circle", color: AccessTheme.secondaryText)
            }
            ForEach(Array(record.barriers.enumerated()), id: \.offset) { _, barrier in
                RecordedLine(barrier, symbol: FactorKind.barrier.symbolName, color: AccessTheme.barrier)
            }
        }
        .font(.footnote)
    }

    private func spokenText(_ side: String, _ records: [RouteStage]) -> String {
        guard !records.isEmpty else { return "\(side) visit. Not recorded" }
        var parts = ["\(side) visit"]
        for record in records {
            parts += [record.activity, record.outcome.displayName]
            parts += record.helpers.map { "Helped: \($0.label), \($0.dependability.displayName)" }
            if let gap = record.gap, gap != .outcome { parts.append(gap.message) }
            parts += record.barriers.map { "Difficult: \($0)" }
        }
        return parts.joined(separator: ". ")
    }
}

private struct RecordedLine: View {
    let text: String
    let symbol: String
    let color: Color
    var tintsText = false

    init(_ text: String, symbol: String, color: Color, tintsText: Bool = false) {
        self.text = text
        self.symbol = symbol
        self.color = color
        self.tintsText = tintsText
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Space.s) {
            Image(systemName: symbol)
                .foregroundStyle(color)
                .frame(minWidth: 16)
                .accessibilityHidden(true)
            Text(text)
                .foregroundStyle(tintsText ? color : .primary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
