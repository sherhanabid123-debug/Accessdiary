import AccessDiaryCore
import SwiftData
import SwiftUI

struct PlaceDetailView: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let place: Place

    @ScaledMetric(relativeTo: .footnote) private var rowIconWidth: CGFloat = 18
    @State private var showingRecordSheet = false
    @State private var showMoreDetails = false

    private var brief: PreparationBrief {
        PreparationEngine.makeBrief(for: place)
    }

    private var visits: [Visit] {
        place.sortedVisitsNewestFirst
    }

    private var mayNotBeThereWarnings: [SupportWarning] {
        brief.uncertainSupportWarnings + brief.variableSupportNotes
    }

    private var mayNotBeThereKeys: Set<String> {
        Set(mayNotBeThereWarnings.map {
            "\($0.factorLabel.trimmingCharacters(in: .whitespacesAndNewlines).lowercased())|\($0.source.rawValue)"
        })
    }

    private var predictableFacilitators: [FactorCount] {
        brief.helpfulFacilitators.filter { fac in
            let key = "\(fac.label.trimmingCharacters(in: .whitespacesAndNewlines).lowercased())|\(fac.source.rawValue)"
            return !mayNotBeThereKeys.contains(key)
        }
    }

    private var userAuthoredReminders: [SourcedReminder] {
        brief.sourcedReminders.filter(\.isUserAuthored)
    }

    private var generatedReminders: [SourcedReminder] {
        brief.sourcedReminders.filter { !$0.isUserAuthored }
    }

    private var hasMoreDetailsContent: Bool {
        !generatedReminders.isEmpty
            || (brief.sourcedReminders.isEmpty && !brief.prepChecklist.isEmpty)
            || brief.latestOutcomeDescription != nil
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.xl) {
                placeHeaderCard
                beforeYouGoCard
                actionButtonsRow
                visitHistorySection

                if !place.goals.isEmpty {
                    linkedGoalsSection
                }
            }
            .padding(.horizontal, Space.l)
            .padding(.top, Space.m)
            .padding(.bottom, Space.s)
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
        VStack(alignment: .leading, spacing: Space.s) {
            AccessibilityAdaptiveStack(spacing: Space.s, horizontalAlignment: .leading, verticalAlignment: .center) {
                Label(place.category.displayName, systemImage: place.category.symbolName)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AccessTheme.primary)
                    .fixedSize(horizontal: false, vertical: true)

                if !dynamicTypeSize.isAccessibilitySize {
                    Spacer(minLength: 4)
                }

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
                    .foregroundStyle(AccessTheme.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if brief.hasMixedSources {
                Text("Includes both your personal visits and bundled sample records.")
                    .font(.footnote)
                    .foregroundStyle(AccessTheme.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessCard()
    }

    /// Leads with the most dependable recorded journey. Places without one keep the summary of observations.
    private var beforeYouGoCard: some View {
        let selection = RouteEngine.selectRoute(for: place)

        return VStack(alignment: .leading, spacing: Space.l) {
            VStack(alignment: .leading, spacing: Space.xs) {
                Label("Before You Go", systemImage: "checklist")
                    .font(.title3.bold())
                    .foregroundStyle(AccessTheme.primary)

                if let lastVisited = brief.lastVisitedAt {
                    Text("Last visited \(lastVisited.formatted(date: .abbreviated, time: .omitted))")
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(AccessTheme.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            if let selection, let route = selection.recommended {
                RecommendedRouteView(
                    route: route,
                    reason: selection.reason,
                    visit: visits.first { $0.id == route.id }
                )

                verificationNote

                if !selection.alternatives.isEmpty {
                    OtherRoutesView(title: "Other visits", options: selection.alternatives, visits: visits)
                }

                remindersSection
                moreDetailsSection(leadsWithRoute: true)
            } else {
                verificationNote

                if let selection {
                    Label(selection.reason, systemImage: "info.circle")
                        .font(.subheadline)
                        .fixedSize(horizontal: false, vertical: true)
                }

                observationSections
                remindersSection
                moreDetailsSection(leadsWithRoute: false)
            }
        }
        .accessCard()
    }

    private var verificationNote: some View {
        // Historical vs current verification disclaimer
        HStack(alignment: .top, spacing: Space.s) {
            Image(systemName: "clock.arrow.circlepath")
                .foregroundStyle(AccessTheme.secondaryText)
                .padding(.top, 1)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: Space.xs) {
                Text(brief.verificationDisclaimer)
                    .font(.footnote)
                    .foregroundStyle(AccessTheme.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)

                if brief.hasSampleObservations {
                    Text(brief.hasMixedSources
                         ? "Observations marked Sample are included for demonstration and are not personally verified."
                         : "These are sample visits for demonstration, not your own.")
                        .font(.footnote)
                        .foregroundStyle(AccessTheme.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(Space.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: AccessTheme.innerCornerRadius, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var observationSections: some View {
        // 1. May not be there (uncertain + variable support, each shown once)
        if !mayNotBeThereWarnings.isEmpty {
            VStack(alignment: .leading, spacing: Space.m) {
                Label("May not be there", systemImage: "exclamationmark.bubble.fill")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(AccessTheme.uncertain)
                    .fixedSize(horizontal: false, vertical: true)

                ForEach(mayNotBeThereWarnings) { warning in
                    MayNotBeThereRow(
                        warning: warning,
                        showSourceBadge: brief.hasMixedSources,
                        showPersonalBadge: brief.hasMixedSources
                    )
                }
            }
            .padding(Space.m)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(AccessTheme.uncertainSoft, in: RoundedRectangle(cornerRadius: AccessTheme.innerCornerRadius, style: .continuous))
        }

        // 2. Watch out for (barriers)
        if !brief.recurringBarriers.isEmpty {
            VStack(alignment: .leading, spacing: Space.m) {
                Text("Watch out for")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AccessTheme.barrier)

                ForEach(brief.recurringBarriers) { barrier in
                    BarrierSummaryRow(
                        barrier: barrier,
                        showSourceBadge: brief.hasMixedSources,
                        showPersonalBadge: brief.hasMixedSources,
                        isAccessibilitySize: dynamicTypeSize.isAccessibilitySize
                    )
                }
            }
        }

        // 3. What worked before (predictable/remaining facilitators, no duplicates)
        if !predictableFacilitators.isEmpty {
            VStack(alignment: .leading, spacing: Space.m) {
                Text("What worked before")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AccessTheme.facilitator)

                ForEach(predictableFacilitators) { fac in
                    FacilitatorSummaryRow(
                        facilitator: fac,
                        showSourceBadge: brief.hasMixedSources,
                        showPersonalBadge: brief.hasMixedSources
                    )
                }
            }
        }
    }

    @ViewBuilder
    private var remindersSection: some View {
        // 4. My reminders (user-authored reminders)
        if !userAuthoredReminders.isEmpty {
            VStack(alignment: .leading, spacing: Space.m) {
                Text("My reminders")
                    .font(.subheadline.weight(.semibold))

                ForEach(userAuthoredReminders) { reminder in
                    HStack(alignment: .top, spacing: Space.s) {
                        Image(systemName: "bookmark.fill")
                            .font(.footnote)
                            .foregroundStyle(AccessTheme.primary)
                            .frame(minWidth: rowIconWidth, alignment: .center)
                            .padding(.top, 3)
                            .accessibilityHidden(true)

                        VStack(alignment: .leading, spacing: Space.xs) {
                            Text(reminder.text)
                                .font(.subheadline)
                                .foregroundStyle(.primary)
                                .lineSpacing(1.5)
                                .fixedSize(horizontal: false, vertical: true)

                            if brief.hasMixedSources {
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
        }
    }

    @ViewBuilder
    private func moreDetailsSection(leadsWithRoute: Bool) -> some View {
        // 5. More details (generated checklist items + last visit summary)
        if leadsWithRoute || hasMoreDetailsContent {
            Divider()

            DisclosureGroup(
                isExpanded: Binding(
                    get: { showMoreDetails },
                    set: { newValue in
                        if reduceMotion {
                            showMoreDetails = newValue
                        } else {
                            withAnimation(AccessTheme.motion) {
                                showMoreDetails = newValue
                            }
                        }
                    }
                )
            ) {
                VStack(alignment: .leading, spacing: Space.l) {
                    if leadsWithRoute {
                        observationSections
                    }

                    if let latestOutcome = brief.latestOutcomeDescription {
                        VStack(alignment: .leading, spacing: Space.xs) {
                            Text("Latest Visit Summary")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(AccessTheme.secondaryText)
                            Text(latestOutcome)
                                .font(.footnote)
                                .foregroundStyle(.primary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .accessibilityElement(children: .combine)
                    }

                    if !generatedReminders.isEmpty {
                        VStack(alignment: .leading, spacing: Space.s) {
                            Text("Generated Preparation Checklist")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(AccessTheme.secondaryText)

                            ForEach(generatedReminders) { reminder in
                                HStack(alignment: .top, spacing: Space.s) {
                                    Image(systemName: "checkmark.circle")
                                        .font(.footnote)
                                        .foregroundStyle(AccessTheme.primary)
                                        .padding(.top, 2)
                                        .accessibilityHidden(true)

                                    VStack(alignment: .leading, spacing: Space.xs) {
                                        Text(reminder.text)
                                            .font(.footnote)
                                            .foregroundStyle(.primary)
                                            .lineSpacing(1.5)
                                            .fixedSize(horizontal: false, vertical: true)

                                        if brief.hasMixedSources {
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
                    } else if brief.sourcedReminders.isEmpty && !brief.prepChecklist.isEmpty {
                        VStack(alignment: .leading, spacing: Space.s) {
                            ForEach(brief.prepChecklist, id: \.self) { item in
                                Label(item, systemImage: "checkmark.circle")
                                    .font(.footnote)
                                    .foregroundStyle(AccessTheme.secondaryText)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                }
                .padding(.top, 8)
            } label: {
                Text("More details")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AccessTheme.primary)
                    .frame(minHeight: 44, alignment: .leading)
                    // On the label only: on the group, it would replace the text of everything inside for VoiceOver.
                    .accessibilityHint(
                        leadsWithRoute
                            ? "Shows everything recorded across your visits here."
                            : "Shows generated preparation checklist and latest visit summary."
                    )
            }
        }
    }

    private var actionButtonsRow: some View {
        VStack(spacing: Space.m) {
            Button {
                showingRecordSheet = true
            } label: {
                Label("Log New Visit", systemImage: "plus.circle.fill")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 48)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)

            if visits.count >= 2 {
                NavigationLink {
                    VisitComparisonView(place: place)
                } label: {
                    Label("Compare Visits", systemImage: "arrow.left.arrow.right")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.bordered)
                .buttonBorderShape(.capsule)
                .tint(Color(uiColor: .secondaryLabel))
                .foregroundStyle(AccessTheme.primary)
            }
        }
    }

    private var visitHistorySection: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            Text("Recorded Visits (\(visits.count))")
                .font(.title3.bold())
                .accessibilityAddTraits(.isHeader)

            if visits.isEmpty {
                Text("No visits recorded at \(place.name) yet.")
                    .font(.subheadline)
                    .foregroundStyle(AccessTheme.secondaryText)
                    .accessCard()
            } else {
                ForEach(visits) { visit in
                    NavigationLink {
                        JourneyReplayView(visit: visit)
                    } label: {
                        VisitRowCard(visit: visit, showPlaceName: false)
                    }
                    .buttonStyle(CardButtonStyle())
                }
            }
        }
    }

    private var linkedGoalsSection: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            Text("Linked Goals")
                .font(.title3.bold())
                .accessibilityAddTraits(.isHeader)
            ForEach(place.goals) { goal in
                VStack(alignment: .leading, spacing: Space.xs) {
                    Label(goal.title, systemImage: goal.status.symbolName)
                        .font(.subheadline.weight(.semibold))
                    if !goal.preferredStrategy.isEmpty {
                        Text(goal.preferredStrategy)
                            .font(.footnote)
                            .foregroundStyle(AccessTheme.secondaryText)
                    }
                }
                .accessCard()
                .accessibilityElement(children: .combine)
            }
        }
    }
}

private struct MayNotBeThereRow: View {
    let warning: SupportWarning
    let showSourceBadge: Bool
    let showPersonalBadge: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            Text("• \(warning.message)")
                .font(.subheadline)
                .foregroundStyle(.primary)
                .lineSpacing(1.5)
                .fixedSize(horizontal: false, vertical: true)

            ViewThatFits(in: .horizontal) {
                HStack(spacing: Space.s) {
                    if showSourceBadge {
                        ObservationSourceBadge(
                            source: warning.source,
                            showPersonalBadge: showPersonalBadge
                        )
                    }
                    CompactDependabilityPill(dependability: warning.dependability)
                }

                VStack(alignment: .leading, spacing: Space.xs) {
                    if showSourceBadge {
                        ObservationSourceBadge(
                            source: warning.source,
                            showPersonalBadge: showPersonalBadge
                        )
                    }
                    CompactDependabilityPill(dependability: warning.dependability)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

struct PlaceDetailBadgePill: View {
    let title: String
    let symbolName: String
    let foregroundColor: Color
    let backgroundColor: Color
    let accessibilityText: String
    var accessibilityHintText: String?

    var body: some View {
        HStack(spacing: Space.xs) {
            Image(systemName: symbolName)
                .font(.caption.weight(.semibold))
                .accessibilityHidden(true)

            Text(title)
                .font(.caption.weight(.semibold))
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

struct CompactDependabilityPill: View {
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
    @ScaledMetric(relativeTo: .footnote) private var rowIconWidth: CGFloat = 18

    private var showsMetadata: Bool {
        barrier.count > 1 || (showSourceBadge && (barrier.source != .personal || showPersonalBadge))
    }

    @ViewBuilder
    private var metadataBadges: some View {
        HStack(spacing: Space.s) {
            if barrier.count > 1 {
                Text("\(barrier.count)×")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AccessTheme.secondaryText)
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
        HStack(alignment: .top, spacing: Space.s) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(AccessTheme.barrier)
                .font(.footnote)
                .frame(minWidth: rowIconWidth, alignment: .center)
                .padding(.top, 2)
                .accessibilityHidden(true)

            if !showsMetadata {
                Text(barrier.label)
                    .font(.footnote)
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else if isAccessibilitySize {
                stackedContent
            } else {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .center, spacing: Space.s) {
                        Text(barrier.label)
                            .font(.footnote)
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
        VStack(alignment: .leading, spacing: Space.xs) {
            Text(barrier.label)
                .font(.footnote)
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
    @ScaledMetric(relativeTo: .footnote) private var rowIconWidth: CGFloat = 18

    private var showsSource: Bool {
        showSourceBadge && (facilitator.source != .personal || showPersonalBadge)
    }

    var body: some View {
        HStack(alignment: .top, spacing: Space.s) {
            Image(systemName: "hand.thumbsup.fill")
                .foregroundStyle(AccessTheme.facilitator)
                .font(.footnote)
                .frame(minWidth: rowIconWidth, alignment: .center)
                .padding(.top, 2)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: Space.xs) {
                Text(facilitator.label)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)

                if showsSource || facilitator.dependability != nil {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: Space.s) {
                            sourceBadgeView
                            dependabilityBadgeView
                        }
                        VStack(alignment: .leading, spacing: Space.xs) {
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
        VStack(alignment: .leading, spacing: Space.s) {
            HStack(alignment: .top, spacing: Space.s) {
                VStack(alignment: .leading, spacing: Space.xs) {
                    if showPlaceName, let place = visit.place {
                        Text(place.name)
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(AccessTheme.primary)
                    }
                    Text(visit.title)
                        .font(.headline)
                        .foregroundStyle(.primary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(visit.visitedAt.formatted(date: .abbreviated, time: .omitted))
                        .font(.footnote)
                        .foregroundStyle(AccessTheme.secondaryText)
                }
                Spacer(minLength: 4)
                HStack(spacing: Space.s) {
                    if visit.isSampleData {
                        SampleDataBadge()
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: true)
                            .layoutPriority(1)
                    }
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(AccessTheme.secondaryText)
                        .accessibilityHidden(true)
                }
            }

            AccessibilityAdaptiveStack(spacing: Space.m, horizontalAlignment: .leading, verticalAlignment: .center) {
                Label(
                    visit.isMultiStageJourney ? "\(visit.encounters.count)-Stage Journey" : "Single Moment",
                    systemImage: visit.isMultiStageJourney ? "point.topleft.down.to.point.bottomright.curvepath.fill" : "bookmark.fill"
                )
                .font(.footnote.weight(.medium))
                .foregroundStyle(AccessTheme.secondaryText)

                if visit.uncertainSupportCount > 0 {
                    Label("\(visit.uncertainSupportCount) uncertain support", systemImage: "exclamationmark.bubble.fill")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(AccessTheme.uncertain)
                }
            }
        }
        .accessCard()
        .accessibilityElement(children: .combine)
    }
}
