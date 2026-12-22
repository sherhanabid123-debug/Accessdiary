import AccessDiaryCore
import SwiftData
import SwiftUI

struct PlaceDetailView: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let place: Place

    @State private var showingRecordSheet = false

    private var brief: PreparationBrief {
        PreparationEngine.makeBrief(for: place)
    }

    private var visits: [Visit] {
        place.sortedVisitsNewestFirst
    }

    private var displayedBarriers: [FactorCount] {
        let personal = brief.recurringBarriers.filter { $0.source == .personal }
        let sample = brief.recurringBarriers.filter { $0.source != .personal }
        return personal + sample.prefix(4)
    }

    private var displayedFacilitators: [FactorCount] {
        let personal = brief.helpfulFacilitators.filter { $0.source == .personal }
        let sample = brief.helpfulFacilitators.filter { $0.source != .personal }
        return personal + sample.prefix(4)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                placeHeaderCard
                beforeYouGoCard
                actionButtonsRow
                visitHistorySection

                if !place.goals.isEmpty {
                    linkedGoalsSection
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 8)
        }
        .safeAreaPadding(.bottom, 16)
        .modifier(PlaceDetailScrollEdgeModifier())
        .background(Color(.systemGroupedBackground))
        .navigationTitle(place.name)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showingRecordSheet) {
            RecordExperienceSheet(preselectedPlace: place)
        }
    }

    private var placeHeaderCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            AccessibilityAdaptiveStack(spacing: 8, horizontalAlignment: .leading, verticalAlignment: .center) {
                Label(place.category.displayName, systemImage: place.category.symbolName)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AccessTheme.primary)
                    .fixedSize(horizontal: false, vertical: true)

                Spacer(minLength: 4)

                if place.isSampleData {
                    SampleDataBadge()
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: true)
                        .layoutPriority(1)
                }
            }

            if !place.notes.isEmpty {
                Text(place.notes)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if brief.hasMixedSources {
                Text("Includes both your personal visits and bundled sample records.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessCard()
    }

    private var beforeYouGoCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            AccessibilityAdaptiveStack(spacing: 8, horizontalAlignment: .leading, verticalAlignment: .firstTextBaseline) {
                Label("Before You Go", systemImage: "checklist")
                    .font(.title3.bold())
                    .foregroundStyle(AccessTheme.primary)

                Spacer(minLength: 4)

                if let lastVisited = brief.lastVisitedAt {
                    Text(lastVisited.formatted(date: .abbreviated, time: .omitted))
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                        .accessibilityLabel("Last visited \(lastVisited.formatted(date: .abbreviated, time: .omitted))")
                }
            }

            // Explicit historical vs current verification notice
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "clock.arrow.circlepath")
                    .foregroundStyle(.secondary)
                    .padding(.top, 1)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 4) {
                    Text(brief.verificationDisclaimer)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)

                    if brief.hasSampleObservations {
                        Text("Observations marked Sample are included for demonstration and are not personally verified.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .accessibilityElement(children: .combine)

            if !brief.uncertainSupportWarnings.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Label("Support That May Not Be Available Again", systemImage: "exclamationmark.bubble.fill")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(AccessTheme.uncertain)
                        .fixedSize(horizontal: false, vertical: true)

                    ForEach(brief.uncertainSupportWarnings) { warning in
                        VStack(alignment: .leading, spacing: 4) {
                            Text("• \(warning.message)")
                                .font(.subheadline)
                                .foregroundStyle(.primary)
                                .lineSpacing(1.5)
                                .fixedSize(horizontal: false, vertical: true)

                            if brief.hasSampleObservations {
                                ObservationSourceBadge(
                                    source: warning.source,
                                    showPersonalBadge: brief.hasMixedSources
                                )
                            }
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(AccessTheme.uncertainSoft, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }

            if !brief.variableSupportNotes.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Label("Availability Varies", systemImage: "clock.badge.questionmark")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AccessTheme.variable)
                        .fixedSize(horizontal: false, vertical: true)

                    ForEach(brief.variableSupportNotes) { note in
                        VStack(alignment: .leading, spacing: 4) {
                            Text("• \(note.message)")
                                .font(.caption)
                                .foregroundStyle(.primary)
                                .lineSpacing(1.5)
                                .fixedSize(horizontal: false, vertical: true)

                            if brief.hasSampleObservations {
                                ObservationSourceBadge(
                                    source: note.source,
                                    showPersonalBadge: brief.hasMixedSources
                                )
                            }
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(AccessTheme.variableSoft, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }

            if !brief.sourcedReminders.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Preparation Reminders")
                        .font(.subheadline.weight(.semibold))

                    ForEach(brief.sourcedReminders) { reminder in
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: "checkmark.circle")
                                .font(.subheadline)
                                .foregroundStyle(AccessTheme.primary)
                                .padding(.top, 2)
                                .accessibilityHidden(true)

                            VStack(alignment: .leading, spacing: 4) {
                                Text(reminder.text)
                                    .font(.subheadline)
                                    .foregroundStyle(.primary)
                                    .lineSpacing(1.5)
                                    .fixedSize(horizontal: false, vertical: true)

                                if brief.hasSampleObservations {
                                    ObservationSourceBadge(
                                        source: reminder.source,
                                        showPersonalBadge: brief.hasMixedSources
                                    )
                                }
                            }
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            } else if !brief.prepChecklist.isEmpty {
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

            if !displayedBarriers.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Barriers Noted Here")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(AccessTheme.barrier)

                    ForEach(displayedBarriers) { barrier in
                        BarrierSummaryRow(
                            barrier: barrier,
                            showSourceBadge: brief.hasSampleObservations,
                            showPersonalBadge: brief.hasMixedSources,
                            isAccessibilitySize: dynamicTypeSize.isAccessibilitySize
                        )
                    }
                }
            }

            if !displayedFacilitators.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Text("What Helped Here")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(AccessTheme.facilitator)

                    ForEach(displayedFacilitators) { fac in
                        FacilitatorSummaryRow(
                            facilitator: fac,
                            showSourceBadge: brief.hasSampleObservations,
                            showPersonalBadge: brief.hasMixedSources
                        )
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
                .accessibilityElement(children: .combine)
            }
        }
    }
}

private struct PlaceDetailBadgePill: View {
    let title: String
    let symbolName: String
    let foregroundColor: Color
    let backgroundColor: Color
    let accessibilityText: String
    var accessibilityHintText: String?

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: symbolName)
                .font(.caption2.weight(.semibold))
                .accessibilityHidden(true)

            Text(title)
                .font(.caption2.weight(.semibold))
                .lineLimit(1)
        }
        .foregroundStyle(foregroundColor)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(backgroundColor, in: Capsule())
        .fixedSize(horizontal: true, vertical: true)
        .layoutPriority(1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
        .accessibilityHint(accessibilityHintText ?? "")
    }
}

private struct ObservationSourceBadge: View {
    let source: ObservationSource
    let showPersonalBadge: Bool

    var body: some View {
        switch source {
        case .sample:
            PlaceDetailBadgePill(
                title: "Sample",
                symbolName: "sparkles",
                foregroundColor: AccessTheme.sampleAccent,
                backgroundColor: AccessTheme.sampleSoft,
                accessibilityText: "Bundled sample data"
            )
        case .personal:
            if showPersonalBadge {
                PlaceDetailBadgePill(
                    title: "Personal",
                    symbolName: "person.fill",
                    foregroundColor: AccessTheme.primary,
                    backgroundColor: AccessTheme.primarySoft,
                    accessibilityText: "From your personal visit"
                )
            }
        case .mixed:
            PlaceDetailBadgePill(
                title: "Personal & Sample",
                symbolName: "person.2.fill",
                foregroundColor: AccessTheme.sampleAccent,
                backgroundColor: AccessTheme.sampleSoft,
                accessibilityText: "From personal and sample visits"
            )
        }
    }
}

private struct CompactDependabilityPill: View {
    let dependability: SupportDependability

    private var tint: Color {
        switch dependability {
        case .predictable: return AccessTheme.facilitator
        case .variable: return AccessTheme.variable
        case .uncertain: return AccessTheme.uncertain
        }
    }

    private var background: Color {
        switch dependability {
        case .predictable: return AccessTheme.facilitatorSoft
        case .variable: return AccessTheme.variableSoft
        case .uncertain: return AccessTheme.uncertainSoft
        }
    }

    var body: some View {
        PlaceDetailBadgePill(
            title: dependability.shortLabel,
            symbolName: dependability.symbolName,
            foregroundColor: tint,
            backgroundColor: background,
            accessibilityText: "Support dependability: \(dependability.displayName)",
            accessibilityHintText: dependability.guidanceNote
        )
    }
}

private struct BarrierSummaryRow: View {
    let barrier: FactorCount
    let showSourceBadge: Bool
    let showPersonalBadge: Bool
    let isAccessibilitySize: Bool

    private var showsMetadata: Bool {
        barrier.count > 1 || (showSourceBadge && (barrier.source != .personal || showPersonalBadge))
    }

    @ViewBuilder
    private var metadataBadges: some View {
        HStack(spacing: 6) {
            if barrier.count > 1 {
                Text("\(barrier.count)×")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: true, vertical: true)
                    .accessibilityLabel("Recorded \(barrier.count) times")
            }
            if showSourceBadge {
                ObservationSourceBadge(
                    source: barrier.source,
                    showPersonalBadge: showPersonalBadge
                )
            }
        }
    }

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(AccessTheme.barrier)
                .font(.caption)
                .frame(width: 16, alignment: .center)
                .padding(.top, 2)
                .accessibilityHidden(true)

            if !showsMetadata {
                Text(barrier.label)
                    .font(.caption)
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else if isAccessibilitySize {
                stackedContent
            } else {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .center, spacing: 8) {
                        Text(barrier.label)
                            .font(.caption)
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)

                        Spacer(minLength: 6)

                        metadataBadges
                    }

                    stackedContent
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var stackedContent: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(barrier.label)
                .font(.caption)
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)

            metadataBadges
        }
    }
}

private struct FacilitatorSummaryRow: View {
    let facilitator: FactorCount
    let showSourceBadge: Bool
    let showPersonalBadge: Bool

    private var showsSource: Bool {
        showSourceBadge && (facilitator.source != .personal || showPersonalBadge)
    }

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "hand.thumbsup.fill")
                .foregroundStyle(AccessTheme.facilitator)
                .font(.caption)
                .frame(width: 16, alignment: .center)
                .padding(.top, 2)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 5) {
                Text(facilitator.label)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)

                if showsSource || facilitator.dependability != nil {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 6) {
                            sourceBadgeView
                            dependabilityBadgeView
                        }
                        VStack(alignment: .leading, spacing: 4) {
                            sourceBadgeView
                            dependabilityBadgeView
                        }
                    }
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var sourceBadgeView: some View {
        if showSourceBadge {
            ObservationSourceBadge(
                source: facilitator.source,
                showPersonalBadge: showPersonalBadge
            )
        }
    }

    @ViewBuilder
    private var dependabilityBadgeView: some View {
        if let dep = facilitator.dependability {
            CompactDependabilityPill(dependability: dep)
        }
    }
}

private struct PlaceDetailScrollEdgeModifier: ViewModifier {
    func body(content: Content) -> some View {
        #if os(iOS)
        if #available(iOS 26.0, *) {
            content.scrollEdgeEffectStyle(.soft, for: .bottom)
        } else {
            content
        }
        #else
        content
        #endif
    }
}

struct VisitRowCard: View {
    let visit: Visit
    var showPlaceName: Bool = true

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .leading, spacing: 3) {
                    if showPlaceName, let place = visit.place {
                        Text(place.name)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(AccessTheme.primary)
                    }
                    Text(visit.title)
                        .font(.headline)
                        .foregroundStyle(.primary)
                        .multilineTextAlignment(.leading)
                    Text(visit.visitedAt.formatted(date: .abbreviated, time: .omitted))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 4)
                HStack(spacing: 6) {
                    if visit.isSampleData {
                        SampleDataBadge()
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: true)
                            .layoutPriority(1)
                    }
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.tertiary)
                        .accessibilityHidden(true)
                }
            }

            AccessibilityAdaptiveStack(spacing: 10, horizontalAlignment: .leading, verticalAlignment: .center) {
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
