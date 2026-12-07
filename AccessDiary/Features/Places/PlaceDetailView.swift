import AccessDiaryCore
import SwiftData
import SwiftUI

struct PlaceDetailView: View {
    let place: Place

    @State private var showingRecordSheet = false

    private var brief: PreparationBrief {
        PreparationEngine.makeBrief(for: place)
    }

    private var visits: [Visit] {
        place.sortedVisitsNewestFirst
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                placeHeaderCard
                beforeYouGoCard
                actionButtonsRow
                visitHistorySection

                if !place.goals.isEmpty {
                    linkedGoalsSection
                }
            }
            .padding()
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(place.name)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showingRecordSheet) {
            RecordExperienceSheet(preselectedPlace: place)
        }
    }

    private var placeHeaderCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label(place.category.displayName, systemImage: place.category.symbolName)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AccessTheme.primary)
                Spacer()
                if place.isSampleData {
                    SampleDataBadge()
                }
            }

            if !place.notes.isEmpty {
                Text(place.notes)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessCard()
    }

    private var beforeYouGoCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label("Before You Go", systemImage: "checklist")
                    .font(.title3.bold())
                    .foregroundStyle(AccessTheme.primary)
                Spacer()
                if let lastVisited = brief.lastVisitedAt {
                    Text(lastVisited.formatted(date: .abbreviated, time: .omitted))
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                }
            }

            // Explicit historical vs current verification notice
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "clock.arrow.circlepath")
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                Text(brief.verificationDisclaimer)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 10, style: .continuous))

            if !brief.uncertainSupportWarnings.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Label("Support That May Not Be Available Again", systemImage: "exclamationmark.bubble.fill")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(AccessTheme.uncertain)

                    ForEach(brief.uncertainSupportWarnings) { warning in
                        Text("• \(warning.message)")
                            .font(.subheadline)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(AccessTheme.uncertainSoft, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }

            if !brief.variableSupportNotes.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Label("Availability Varies", systemImage: "clock.badge.questionmark")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AccessTheme.variable)

                    ForEach(brief.variableSupportNotes) { note in
                        Text("• \(note.message)")
                            .font(.caption)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(AccessTheme.variableSoft, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }

            if !brief.prepChecklist.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Preparation Reminders")
                        .font(.subheadline.weight(.semibold))
                    ForEach(brief.prepChecklist, id: \.self) { item in
                        Label(item, systemImage: "checkmark.circle")
                            .font(.subheadline)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }

            if !brief.recurringBarriers.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Barriers Noted Here")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(AccessTheme.barrier)
                    ForEach(brief.recurringBarriers.prefix(4)) { barrier in
                        HStack {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(AccessTheme.barrier)
                                .font(.caption)
                            Text(barrier.label)
                                .font(.caption)
                            Spacer()
                            if barrier.count > 1 {
                                Text("\(barrier.count)×")
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }

            if !brief.helpfulFacilitators.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("What Helped Here")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(AccessTheme.facilitator)
                    ForEach(brief.helpfulFacilitators.prefix(4)) { fac in
                        HStack {
                            Image(systemName: "hand.thumbsup.fill")
                                .foregroundStyle(AccessTheme.facilitator)
                                .font(.caption)
                            Text(fac.label)
                                .font(.caption)
                            Spacer()
                            if let dep = fac.dependability {
                                DependabilityBadge(dependability: dep, compact: true)
                            }
                        }
                    }
                }
            }
        }
        .accessCard()
    }

    private var actionButtonsRow: some View {
        AccessibilityAdaptiveStack(spacing: 12) {
            Button {
                showingRecordSheet = true
            } label: {
                Label("Log New Visit", systemImage: "plus.circle.fill")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: AccessTheme.minTouchTarget)
            }
            .buttonStyle(.borderedProminent)

            if visits.count >= 2 {
                NavigationLink {
                    VisitComparisonView(place: place)
                } label: {
                    Label("Compare Visits", systemImage: "arrow.left.arrow.right")
                        .font(.headline)
                        .frame(maxWidth: .infinity, minHeight: AccessTheme.minTouchTarget)
                }
                .buttonStyle(.bordered)
            }
        }
    }

    private var visitHistorySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Recorded Visits (\(visits.count))")
                .font(.headline)

            if visits.isEmpty {
                Text("No visits recorded at \(place.name) yet.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .accessCard()
            } else {
                ForEach(visits) { visit in
                    NavigationLink {
                        JourneyReplayView(visit: visit)
                    } label: {
                        VisitRowCard(visit: visit, showPlaceName: false)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var linkedGoalsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Linked Goals")
                .font(.headline)
            ForEach(place.goals) { goal in
                VStack(alignment: .leading, spacing: 4) {
                    Label(goal.title, systemImage: goal.status.symbolName)
                        .font(.subheadline.weight(.semibold))
                    if !goal.preferredStrategy.isEmpty {
                        Text(goal.preferredStrategy)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .accessCard()
            }
        }
    }
}

struct VisitRowCard: View {
    let visit: Visit
    var showPlaceName: Bool = true

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    if showPlaceName, let place = visit.place {
                        Text(place.name)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(AccessTheme.primary)
                    }
                    Text(visit.title)
                        .font(.headline)
                        .foregroundStyle(.primary)
                    Text(visit.visitedAt.formatted(date: .abbreviated, time: .omitted))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if visit.isSampleData {
                    SampleDataBadge()
                }
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }

            HStack(spacing: 10) {
                Label(
                    visit.isMultiStageJourney ? "\(visit.encounters.count)-Stage Journey" : "Single Moment",
                    systemImage: visit.isMultiStageJourney ? "point.topleft.down.to.point.bottomright.curvepath.fill" : "bookmark.fill"
                )
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)

                if visit.uncertainSupportCount > 0 {
                    Label("\(visit.uncertainSupportCount) uncertain support", systemImage: "exclamationmark.bubble.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AccessTheme.uncertain)
                }
            }
        }
        .accessCard()
        .accessibilityElement(children: .combine)
    }
}
