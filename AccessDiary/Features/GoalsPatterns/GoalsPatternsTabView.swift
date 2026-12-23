import AccessDiaryCore
import Charts
import SwiftData
import SwiftUI

struct GoalsPatternsTabView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @Query(sort: \FunctionalGoal.updatedAt, order: .reverse) private var goals: [FunctionalGoal]
    @Query(sort: \Visit.visitedAt, order: .reverse) private var visits: [Visit]
    @Query(sort: \Place.name) private var places: [Place]

    @State private var showingAddGoal = false
    @State private var showDetailedPatterns = false

    private var report: InsightsReport {
        InsightsEngine.analyze(visits: visits)
    }

    private var hasSampleVisits: Bool {
        visits.contains(where: \.isSampleData)
    }

    private var hasDetailedStatistics: Bool {
        !report.topFacilitators.isEmpty || !report.topBarriers.isEmpty || report.totalEncounters > 0
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.xl) {
                    goalsSection
                    patternsOverviewSection

                    if hasDetailedStatistics {
                        detailedPatternsSection
                    }
                }
                .padding(.horizontal, Space.l)
                .padding(.top, Space.m)
                .padding(.bottom, Space.s)
            }
            .safeAreaPadding(.bottom, 16)
            .modifier(GoalsScrollEdgeModifier())
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Goals & Patterns")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingAddGoal = true
                    } label: {
                        Label("Add Goal", systemImage: "plus")
                    }
                }
            }
            .sheet(isPresented: $showingAddGoal) {
                AddGoalSheet(places: places)
            }
        }
    }

    // MARK: - Section 1: My Goals

    private var goalsSection: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            Text("My Goals")
                .font(.title3.bold())
                .accessibilityAddTraits(.isHeader)

            Text("What you're working toward in everyday life—whether independent, adapted, or supported.")
                .font(.footnote)
                .foregroundStyle(AccessTheme.secondaryText)
                .lineSpacing(1.5)
                .fixedSize(horizontal: false, vertical: true)

            if goals.isEmpty {
                ContentUnavailableView(
                    "No Goals Added Yet",
                    systemImage: "target",
                    description: Text("Turn a recurring environmental barrier into a personal preparation or participation goal.")
                )
                .accessCard()
            } else {
                VStack(spacing: Space.m) {
                    ForEach(goals) { goal in
                        GoalCard(goal: goal)
                    }
                }
            }
        }
    }

    // MARK: - Section 2: My Patterns

    private var patternsOverviewSection: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            Text("My Patterns")
                .font(.title3.bold())
                .accessibilityAddTraits(.isHeader)

            Text("Understand recurring barriers, helpful strategies, and support recorded across your experiences.")
                .font(.footnote)
                .foregroundStyle(AccessTheme.secondaryText)
                .lineSpacing(1.5)
                .fixedSize(horizontal: false, vertical: true)

            patternSummaryMetadata

            if report.insights.isEmpty && report.topBarriers.isEmpty && report.topFacilitators.isEmpty {
                Text("Record a few visits to see which environmental features help or hinder most often.")
                    .font(.subheadline)
                    .foregroundStyle(AccessTheme.secondaryText)
                    .accessCard()
            } else if report.insights.isEmpty {
                Text("No recurring highlights yet. Expand Detailed Patterns below to review individual recorded factors and support dependability.")
                    .font(.subheadline)
                    .foregroundStyle(AccessTheme.secondaryText)
                    .accessCard()
            } else {
                VStack(spacing: Space.m) {
                    ForEach(report.insights) { insight in
                        PatternInsightCard(
                            insight: insight,
                            title: formattedInsightTitle(insight),
                            explanation: formattedInsightExplanation(insight),
                            tint: color(for: insight.kind)
                        )
                    }
                }
            }
        }
    }

    private var patternSummaryMetadata: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            Text(formattedPatternSummary(report: report))
                .font(.footnote)
                .foregroundStyle(AccessTheme.secondaryText)
                .lineSpacing(1.5)
                .fixedSize(horizontal: false, vertical: true)

            if hasSampleVisits {
                HStack(spacing: Space.s) {
                    Image(systemName: "sparkles")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AccessTheme.sampleAccent)
                        .accessibilityHidden(true)

                    Text("Includes sample experiences for demonstration.")
                        .font(.footnote)
                        .foregroundStyle(AccessTheme.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(
                    AccessTheme.sampleSoft,
                    in: RoundedRectangle(cornerRadius: AccessTheme.innerCornerRadius, style: .continuous)
                )
                .accessibilityElement(children: .combine)
            }
        }
    }

    // MARK: - Section 3: Detailed Patterns

    private var detailedPatternsSection: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            DisclosureGroup(
                isExpanded: Binding(
                    get: { showDetailedPatterns },
                    set: { newValue in
                        if reduceMotion {
                            showDetailedPatterns = newValue
                        } else {
                            withAnimation(AccessTheme.motion) {
                                showDetailedPatterns = newValue
                            }
                        }
                    }
                )
            ) {
                VStack(alignment: .leading, spacing: Space.l) {
                    if !report.topFacilitators.isEmpty || !report.topBarriers.isEmpty {
                        frequencyChartCard
                    }

                    dependabilitySummaryCard
                }
                .padding(.top, Space.m)
            } label: {
                VStack(alignment: .leading, spacing: Space.xxs) {
                    Text("Detailed Patterns")
                        .font(.headline)
                        .foregroundStyle(.primary)
                    Text("Environmental factor frequencies and support dependability")
                        .font(.footnote)
                        .foregroundStyle(AccessTheme.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.vertical, 2)
                .accessibilityElement(children: .combine)
                .accessibilityHint("Expands detailed charts and support dependability counts.")
            }
            .accessCard()
        }
    }

    private var frequencyChartCard: some View {
        let combined = Array((report.topFacilitators.prefix(3) + report.topBarriers.prefix(3)).prefix(6))
        let counts = combined.map(\.count)
        let maxCount = counts.max() ?? 1
        let allEqual = Set(counts).count == 1
        let xScaleUpper = maxCount == 1 ? 2 : maxCount

        return VStack(alignment: .leading, spacing: Space.m) {
            Text("Most Recorded Environmental Factors")
                .font(.subheadline.weight(.semibold))

            if allEqual && !combined.isEmpty {
                Text(maxCount == 1
                     ? "Each factor was recorded once."
                     : "Each factor was recorded \(maxCount) times.")
                    .font(.footnote)
                    .foregroundStyle(AccessTheme.secondaryText)
            }

            Chart(combined) { item in
                BarMark(
                    x: .value("Count", item.count),
                    y: .value("Factor", item.label)
                )
                .foregroundStyle(item.kind == .barrier ? AccessTheme.barrier : AccessTheme.facilitator)
                .cornerRadius(4)
                .annotation(position: .trailing) {
                    Text("\(item.count)")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AccessTheme.secondaryText)
                }
            }
            .chartXScale(domain: 0...xScaleUpper)
            .chartXAxis {
                if xScaleUpper <= 5 {
                    AxisMarks(values: Array(0...xScaleUpper)) {
                        AxisGridLine()
                        AxisValueLabel()
                    }
                } else {
                    AxisMarks(values: .automatic(desiredCount: 4)) {
                        AxisGridLine()
                        AxisValueLabel()
                    }
                }
            }
            .frame(height: CGFloat(max(combined.count, 1) * 44))
            .accessibilityLabel("Chart of most frequently recorded environmental barriers and facilitators")

            HStack(spacing: Space.l) {
                Label("Facilitator", systemImage: "circle.fill")
                    .font(.caption)
                    .foregroundStyle(AccessTheme.facilitator)
                Label("Barrier", systemImage: "circle.fill")
                    .font(.caption)
                    .foregroundStyle(AccessTheme.barrier)
            }
            .padding(.top, 2)
        }
        .padding(Space.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: AccessTheme.innerCornerRadius, style: .continuous))
    }

    private var dependabilitySummaryCard: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            Text("Facilitator Dependability Across Visits")
                .font(.subheadline.weight(.semibold))

            ForEach(report.dependabilityBreakdown) { item in
                AccessibilityAdaptiveStack(spacing: Space.s, horizontalAlignment: .leading, verticalAlignment: .center) {
                    DependabilityBadge(dependability: item.dependability, compact: false)
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: true)

                    Spacer(minLength: 4)

                    Text("\(item.count) recorded")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(AccessTheme.secondaryText)
                }
                .accessibilityElement(children: .combine)
            }

            Text("Counts reflect past facilitators recorded across visits and do not guarantee future availability.")
                .font(.caption)
                .foregroundStyle(AccessTheme.secondaryText)
                .lineSpacing(1.5)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 2)
        }
        .padding(Space.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: AccessTheme.innerCornerRadius, style: .continuous))
    }

    // MARK: - Presentation Formatting Helpers

    private func formattedPatternSummary(report: InsightsReport) -> String {
        let visitWord = report.totalVisits == 1 ? "recorded visit" : "recorded visits"
        let momentWord = report.totalEncounters == 1 ? "activity moment" : "activity moments"
        if report.totalVisits < 3 {
            return "Limited history so far (\(report.totalVisits) \(visitWord), \(report.totalEncounters) \(momentWord)). Patterns become clearer as you document more experiences."
        }
        return "Derived from \(report.totalVisits) \(visitWord) and \(report.totalEncounters) \(momentWord) stored on this device — not a clinical assessment."
    }

    private func formattedInsightTitle(_ insight: InsightItem) -> String {
        let count = insight.evidenceCount
        if insight.id == "human-support-count" {
            let momentWord = count == 1 ? "activity moment" : "activity moments"
            return "\(count) \(momentWord) relied on human support"
        }
        if insight.id == "adapted-count" {
            let momentWord = count == 1 ? "activity moment" : "activity moments"
            return "Alternative routes or pacing were used in \(count) \(momentWord)"
        }
        return insight.title
    }

    private func formattedInsightExplanation(_ insight: InsightItem) -> String {
        let count = insight.evidenceCount
        if insight.id.hasPrefix("domain-barrier-") {
            let timeWord = count == 1 ? "time" : "times"
            return "Logged \(count) \(timeWord) across your recorded experiences."
        }
        if insight.id.hasPrefix("top-fac-") {
            let expWord = count == 1 ? "recorded experience" : "recorded experiences"
            return "Recorded as a helpful facilitator in \(count) \(expWord)."
        }
        return insight.explanation
    }

    private func color(for kind: FactorKind?) -> Color {
        switch kind {
        case .barrier: return AccessTheme.barrier
        case .facilitator: return AccessTheme.facilitator
        case .none: return AccessTheme.uncertain
        }
    }
}

private struct PatternInsightCard: View {
    let insight: InsightItem
    let title: String
    let explanation: String
    let tint: Color

    var body: some View {
        HStack(alignment: .top, spacing: Space.m) {
            Image(systemName: insight.symbolName)
                .font(.title3)
                .foregroundStyle(tint)
                .frame(minWidth: 24, alignment: .center)
                .padding(.top, 1)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: Space.xs) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)

                Text(explanation)
                    .font(.footnote)
                    .foregroundStyle(AccessTheme.secondaryText)
                    .lineSpacing(1.5)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessCard()
        .accessibilityElement(children: .combine)
    }
}

private struct GoalCard: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let goal: FunctionalGoal

    @State private var isExpanded: Bool = false
    @State private var saveErrorMessage: String?

    private var hasDetails: Bool {
        !goal.preferredStrategy.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || !goal.rationale.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var statusTint: Color {
        switch goal.status {
        case .achieved: return AccessTheme.facilitator
        case .active: return AccessTheme.primary
        case .paused: return Color(uiColor: .secondaryLabel)
        }
    }

    private var statusBackground: Color {
        switch goal.status {
        case .achieved: return AccessTheme.facilitatorSoft
        case .active: return AccessTheme.primarySoft
        case .paused: return Color(uiColor: .tertiarySystemFill)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            // Top row: status symbol + title + Sample badge
            AccessibilityAdaptiveStack(spacing: Space.s, horizontalAlignment: .leading, verticalAlignment: .top) {
                HStack(alignment: .top, spacing: Space.s) {
                    Image(systemName: goal.status.symbolName)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(statusTint)
                        .frame(minWidth: 20, alignment: .center)
                        .padding(.top, 2)
                        .accessibilityHidden(true)

                    Text(goal.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }

                if !dynamicTypeSize.isAccessibilitySize {
                    Spacer(minLength: 4)
                }

                if goal.isSampleData {
                    SampleDataBadge()
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: true)
                        .layoutPriority(1)
                }
            }

            if let place = goal.relatedPlace {
                Label(place.name, systemImage: place.category.symbolName)
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(AccessTheme.primary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            // Status picker menu + optional Expand/Collapse control
            AccessibilityAdaptiveStack(spacing: Space.m, horizontalAlignment: .leading, verticalAlignment: .center) {
                Menu {
                    ForEach(GoalStatus.allCases) { status in
                        Button {
                            let previousStatus = goal.status
                            let previousUpdatedAt = goal.updatedAt
                            goal.status = status
                            goal.updatedAt = Date()
                            do {
                                try modelContext.save()
                            } catch {
                                goal.status = previousStatus
                                goal.updatedAt = previousUpdatedAt
                                saveErrorMessage = error.localizedDescription
                            }
                        } label: {
                            Label(status.displayName, systemImage: status.symbolName)
                        }
                    }
                    Divider()
                    Button(role: .destructive) {
                        modelContext.delete(goal)
                        do {
                            try modelContext.save()
                        } catch {
                            modelContext.rollback()
                            saveErrorMessage = error.localizedDescription
                        }
                    } label: {
                        Label("Delete Goal", systemImage: "trash")
                    }
                } label: {
                    HStack(spacing: Space.xs) {
                        Text(goal.status.displayName)
                            .font(.footnote.weight(.semibold))
                            .lineLimit(1)
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.caption.weight(.semibold))
                            .accessibilityHidden(true)
                    }
                    .foregroundStyle(statusTint)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(statusBackground, in: Capsule())
                    .fixedSize(horizontal: true, vertical: true)
                }
                .frame(minHeight: 44)
                .accessibilityLabel("Goal status: \(goal.status.displayName)")
                .accessibilityHint("Opens menu to update status or delete this goal.")

                if !dynamicTypeSize.isAccessibilitySize {
                    Spacer(minLength: 4)
                }

                if hasDetails {
                    Button {
                        if reduceMotion {
                            isExpanded.toggle()
                        } else {
                            withAnimation(AccessTheme.motion) {
                                isExpanded.toggle()
                            }
                        }
                    } label: {
                        HStack(spacing: Space.xs) {
                            Text(isExpanded ? "Hide Details" : "Strategy & Details")
                                .font(.footnote.weight(.semibold))
                                .lineLimit(1)
                            Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                                .font(.caption.weight(.semibold))
                                .accessibilityHidden(true)
                        }
                        .foregroundStyle(AccessTheme.primary)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                        .fixedSize(horizontal: true, vertical: true)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(isExpanded ? "Hide strategy and details" : "Show strategy and details")
                    .accessibilityValue(isExpanded ? "Expanded" : "Collapsed")
                }
            }

            if isExpanded && hasDetails {
                Divider()
                VStack(alignment: .leading, spacing: Space.s) {
                    if !goal.preferredStrategy.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        VStack(alignment: .leading, spacing: Space.xxs) {
                            Text("Preferred Strategy")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(AccessTheme.secondaryText)
                            Text(goal.preferredStrategy)
                                .font(.footnote)
                                .foregroundStyle(.primary)
                                .lineSpacing(1.5)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }

                    if !goal.rationale.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        VStack(alignment: .leading, spacing: Space.xxs) {
                            Text("Why This Matters")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(AccessTheme.secondaryText)
                            Text(goal.rationale)
                                .font(.footnote)
                                .foregroundStyle(AccessTheme.secondaryText)
                                .lineSpacing(1.5)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
        }
        .accessCard()
        .alert("Could Not Update Goal", isPresented: .init(
            get: { saveErrorMessage != nil },
            set: { if !$0 { saveErrorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(saveErrorMessage ?? "")
        }
    }
}

private struct GoalsScrollEdgeModifier: ViewModifier {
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

private struct AddGoalSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    let places: [Place]

    @State private var title: String = ""
    @State private var rationale: String = ""
    @State private var preferredStrategy: String = ""
    @State private var selectedPlaceID: UUID?
    @State private var saveErrorMessage: String?

    var body: some View {
        NavigationStack {
            Form {
                Section("Goal") {
                    TextField("What matters to you? (e.g., Enter library comfortably)", text: $title)
                    TextField("Preferred strategy or support", text: $preferredStrategy, axis: .vertical)
                        .lineLimit(2...3)
                    TextField("Why this matters (optional)", text: $rationale, axis: .vertical)
                        .lineLimit(2...3)
                }

                if !places.isEmpty {
                    Section("Link to Place (Optional)") {
                        Picker("Place", selection: $selectedPlaceID) {
                            Text("None").tag(Optional<UUID>.none)
                            ForEach(places) { place in
                                Text(place.name).tag(Optional(place.id))
                            }
                        }
                    }
                }
            }
            .navigationTitle("New Functional Goal")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !trimmed.isEmpty else { return }
                        let linkedPlace = places.first { $0.id == selectedPlaceID }
                        let goal = FunctionalGoal(
                            title: trimmed,
                            rationale: rationale.trimmingCharacters(in: .whitespacesAndNewlines),
                            preferredStrategy: preferredStrategy.trimmingCharacters(in: .whitespacesAndNewlines),
                            relatedPlace: linkedPlace,
                            isSampleData: false
                        )
                        modelContext.insert(goal)
                        do {
                            try modelContext.save()
                            dismiss()
                        } catch {
                            modelContext.delete(goal)
                            saveErrorMessage = error.localizedDescription
                        }
                    }
                    .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .alert("Could Not Save Goal", isPresented: .init(
                get: { saveErrorMessage != nil },
                set: { if !$0 { saveErrorMessage = nil } }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(saveErrorMessage ?? "")
            }
        }
    }
}
