import AccessDiaryCore
import SwiftData
import SwiftUI

struct PlaceDetailView: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    let place: Place

    @ScaledMetric(relativeTo: .footnote) private var rowIconWidth: CGFloat = 18
    @State private var showingEditSheet = false
    @State private var showingRecordSheet = false
    @State private var showingDeleteConfirmation = false
    @State private var isDeleted = false
    @State private var deleteErrorMessage: String?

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
        // A deleted record can't be read safely, so stop showing it while the screen closes.
        if isDeleted {
            Color(.systemGroupedBackground)
                .ignoresSafeArea()
        } else {
            RecordPage(record: place) { placeContent }
        }
    }

    private var placeContent: some View {
        let selection = RouteEngine.selectRoute(for: place)

        return List {
            aboutSection

            if !visits.isEmpty {
                beforeYouGoSection(selection)
                visitsSection
            }

            if !place.goals.isEmpty {
                goalsSection
            }
        }
        .headerProminence(.increased)
        .navigationTitle(place.name)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showingRecordSheet) {
            RecordExperienceSheet(preselectedPlace: place)
        }
        .sheet(isPresented: $showingEditSheet) {
            PlaceSheet(editing: place)
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    if !place.isSampleData {
                        Button("Edit Place", systemImage: "pencil") {
                            showingEditSheet = true
                        }
                    }
                    Button("Delete Place", systemImage: "trash", role: .destructive) {
                        showingDeleteConfirmation = true
                    }
                } label: {
                    Label("Place Options", systemImage: "ellipsis")
                }
            }
        }
        .alert("Delete \(place.name)?", isPresented: $showingDeleteConfirmation) {
            Button("Delete Place", role: .destructive) { deletePlace() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(Self.deletionMessage(visitCount: place.visits.count, goalCount: place.goals.count))
        }
        .alert("Could Not Delete Place", isPresented: .init(
            get: { deleteErrorMessage != nil },
            set: { if !$0 { deleteErrorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(deleteErrorMessage ?? "")
        }
    }

    /// Says exactly what goes and what stays, because this can remove many visits at once.
    static func deletionMessage(visitCount: Int, goalCount: Int) -> String {
        var sentences: [String] = []
        if visitCount == 1 {
            sentences.append("This also deletes the visit recorded here, with its notes and photos.")
        } else if visitCount > 1 {
            sentences.append("This also deletes the \(visitCount) visits recorded here, with their notes and photos.")
        }
        if goalCount > 0 {
            sentences.append(goalCount == 1 ? "The goal linked to it is kept." : "The \(goalCount) goals linked to it are kept.")
        }
        sentences.append("This cannot be undone.")
        return sentences.joined(separator: " ")
    }

    private func deletePlace() {
        isDeleted = true
        do {
            modelContext.delete(place)
            try modelContext.save()
            dismiss()
        } catch {
            modelContext.rollback()
            isDeleted = false
            deleteErrorMessage = error.localizedDescription
        }
    }

    private var aboutSection: some View {
        Section {
            VStack(alignment: .leading, spacing: Space.s) {
                AccessibilityAdaptiveStack(spacing: Space.s) {
                    Label(place.category.displayName, systemImage: place.category.symbolName)
                        .labelStyle(CompactLabelStyle())
                        .font(.subheadline.weight(.semibold))
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if place.isSampleData {
                        SampleDataBadge()
                    }
                }
                if !place.notes.isEmpty {
                    Text(place.notes)
                        .font(.subheadline)
                        .foregroundStyle(AccessTheme.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.vertical, Space.xs)

            Button {
                showingRecordSheet = true
            } label: {
                Label("Record a Visit", systemImage: "plus")
            }
        } footer: {
            if visits.isEmpty {
                Text("Record your first visit. Next time, this page will show what to expect.")
            }
        }
    }

    /// Leads with the most dependable recorded journey. Places without one show what was recorded instead.
    private func beforeYouGoSection(_ selection: RouteSelection?) -> some View {
        Section {
            if let selection, let route = selection.recommended {
                RecommendedRouteView(route: route, reason: selection.reason)
                    .padding(.vertical, Space.xs)
                if let visit = visits.first(where: { $0.id == route.id }) {
                    NavigationLink("View This Visit") {
                        JourneyReplayView(visit: visit)
                    }
                }
                if !userAuthoredReminders.isEmpty {
                    remindersSection
                        .padding(.vertical, Space.xs)
                }
                NavigationLink("Everything Recorded Here") {
                    recordedDetails(includesObservations: true)
                }
            } else {
                VStack(alignment: .leading, spacing: Space.l) {
                    if let selection {
                        Text(selection.reason)
                            .font(.subheadline)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    observationSections
                    remindersSection
                }
                .padding(.vertical, Space.xs)
                if hasMoreDetailsContent {
                    NavigationLink("More Details") {
                        recordedDetails(includesObservations: false)
                    }
                }
            }
        } header: {
            Text("Before You Go")
        } footer: {
            VStack(alignment: .leading, spacing: Space.xs) {
                Text(brief.verificationDisclaimer)
                if brief.hasSampleObservations {
                    Text(brief.hasMixedSources
                         ? "Anything marked Sample is an example, not your own visit."
                         : "These are example visits, not your own.")
                }
            }
        }
    }

    private func recordedDetails(includesObservations: Bool) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.xl) {
                if includesObservations {
                    observationSections
                }
                moreDetails
            }
            .accessCard()
            .padding(Space.l)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(includesObservations ? "Everything Recorded" : "More Details")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var visitsSection: some View {
        Section("Visits") {
            if visits.count >= 2 {
                NavigationLink {
                    VisitComparisonView(place: place)
                } label: {
                    Label("Compare Visits", systemImage: "arrow.left.arrow.right")
                }
            }
            ForEach(visits) { visit in
                NavigationLink {
                    JourneyReplayView(visit: visit)
                } label: {
                    VisitRow(visit: visit, showsPlace: false)
                }
            }
        }
    }

    private var goalsSection: some View {
        Section("Goals") {
            ForEach(place.goals) { goal in
                NavigationLink {
                    GoalDetailView(goal: goal)
                } label: {
                    VStack(alignment: .leading, spacing: Space.xs) {
                        Text(goal.title)
                            .font(.headline)
                        Text(goal.status.displayName)
                            .font(.footnote)
                            .foregroundStyle(AccessTheme.secondaryText)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.vertical, Space.xs)
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    @ViewBuilder
    private var observationSections: some View {
        // May not be there (uncertain + variable support, each shown once)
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

        // Watch out for (barriers)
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

        // What worked before (predictable/remaining facilitators, no duplicates)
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
        // My reminders (user-authored reminders)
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
    private var moreDetails: some View {
        if let latestOutcome = brief.latestOutcomeDescription {
            VStack(alignment: .leading, spacing: Space.xs) {
                Text("Latest Visit")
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
                Text("Suggested Checklist")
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
