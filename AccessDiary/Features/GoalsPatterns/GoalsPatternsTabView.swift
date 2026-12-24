import AccessDiaryCore
import Charts
import SwiftData
import SwiftUI

struct GoalsPatternsTabView: View {
    @Query(sort: \FunctionalGoal.updatedAt, order: .reverse) private var goals: [FunctionalGoal]
    @Query(sort: \Visit.visitedAt, order: .reverse) private var visits: [Visit]
    @Query(sort: \Place.name) private var places: [Place]

    @State private var showingAddGoal = false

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
            List {
                goalsSection
                patternsSection
            }
            .headerProminence(.increased)
            .navigationTitle("Goals")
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
                GoalSheet(places: places)
            }
        }
    }

    private var goalsSection: some View {
        Section("My Goals") {
            if goals.isEmpty {
                Button("Add a Goal") {
                    showingAddGoal = true
                }
            } else {
                ForEach(goals) { goal in
                    NavigationLink {
                        GoalDetailView(goal: goal)
                    } label: {
                        GoalRow(goal: goal)
                    }
                }
            }
        }
    }

    private var patternsSection: some View {
        Section {
            if report.insights.isEmpty {
                Text(hasDetailedStatistics
                     ? "Nothing has come up more than once yet."
                     : "Record a few visits to see what helps or gets in the way most often.")
                    .font(.subheadline)
                    .foregroundStyle(AccessTheme.secondaryText)
            }
            ForEach(report.insights) { insight in
                PatternInsightRow(
                    insight: insight,
                    title: formattedInsightTitle(insight),
                    explanation: formattedInsightExplanation(insight),
                    tint: color(for: insight.kind)
                )
            }
            if hasDetailedStatistics {
                NavigationLink {
                    PatternDetailsView(report: report)
                } label: {
                    Label("Charts and Details", systemImage: "chart.bar")
                }
            }
        } header: {
            Text("My Patterns")
        } footer: {
            VStack(alignment: .leading, spacing: Space.xs) {
                if report.totalVisits > 0 {
                    Text(formattedPatternSummary(report: report))
                }
                if hasSampleVisits {
                    Text("Includes sample visits.")
                }
            }
        }
    }

    // MARK: - Presentation Formatting Helpers

    private func formattedPatternSummary(report: InsightsReport) -> String {
        let visitWord = report.totalVisits == 1 ? "recorded visit" : "recorded visits"
        let momentWord = report.totalEncounters == 1 ? "moment" : "moments"
        if report.totalVisits < 3 {
            return "Based on only a little so far (\(report.totalVisits) \(visitWord), \(report.totalEncounters) \(momentWord)). Patterns get clearer as you record more."
        }
        return "Based on \(report.totalVisits) \(visitWord) and \(report.totalEncounters) \(momentWord). This is not a medical assessment."
    }

    private func formattedInsightTitle(_ insight: InsightItem) -> String {
        let count = insight.evidenceCount
        let timeWord = count == 1 ? "time" : "times"
        if insight.id == "human-support-count" {
            return "Someone's help was needed \(count) \(timeWord)"
        }
        if insight.id == "adapted-count" {
            return "Another way was found \(count) \(timeWord)"
        }
        return insight.title
    }

    private func formattedInsightExplanation(_ insight: InsightItem) -> String {
        let count = insight.evidenceCount
        if insight.id.hasPrefix("domain-barrier-") {
            let timeWord = count == 1 ? "time" : "times"
            return "Recorded \(count) \(timeWord)."
        }
        if insight.id.hasPrefix("top-fac-") {
            let expWord = count == 1 ? "recorded experience" : "recorded experiences"
            return "Helped in \(count) \(expWord)."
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

/// How often things helped or got in the way, and how dependable the help was.
private struct PatternDetailsView: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let report: InsightsReport

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.l) {
                if !report.topFacilitators.isEmpty || !report.topBarriers.isEmpty {
                    frequencyChartCard
                }
                dependabilitySummaryCard
            }
            .padding(Space.l)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Charts and Details")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var frequencyChartCard: some View {
        let combined = Array((report.topFacilitators.prefix(3) + report.topBarriers.prefix(3)).prefix(6))
        let counts = combined.map(\.count)
        let maxCount = counts.max() ?? 1
        let allEqual = Set(counts).count == 1
        let xScaleUpper = maxCount == 1 ? 2 : maxCount

        return VStack(alignment: .leading, spacing: Space.m) {
            Text("Recorded Most Often")
                .font(.subheadline.weight(.semibold))

            if allEqual && !combined.isEmpty {
                Text(maxCount == 1
                     ? "Each was recorded once."
                     : "Each was recorded \(maxCount) times.")
                    .font(.footnote)
                    .foregroundStyle(AccessTheme.secondaryText)
            }

            if dynamicTypeSize.isAccessibilitySize {
                // Bars and their names overlap at these sizes, so the same counts become a list.
                countList(combined)
            } else {
                Chart(combined) { item in
                    BarMark(
                        x: .value("Count", item.count),
                        y: .value("Factor", item.label)
                    )
                    .foregroundStyle(item.kind == .barrier ? AccessTheme.barrier : AccessTheme.facilitator)
                    .cornerRadius(4)
                    .annotation(position: .trailing) {
                        // The symbol says which kind it is without relying on the bar's colour.
                        HStack(spacing: Space.xs) {
                            Text("\(item.count)")
                            Image(systemName: item.kind.symbolName)
                        }
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AccessTheme.secondaryText)
                    }
                    .accessibilityLabel("\(item.label), \(item.kind == .barrier ? "difficult" : "helped")")
                    .accessibilityValue("Recorded \(item.count) \(item.count == 1 ? "time" : "times")")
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
                .accessibilityLabel("Chart of what was recorded most often, helpful and difficult")

                HStack(spacing: Space.l) {
                    Label("Helped", systemImage: FactorKind.facilitator.symbolName)
                        .font(.caption)
                        .foregroundStyle(AccessTheme.facilitator)
                    Label("Difficult", systemImage: FactorKind.barrier.symbolName)
                        .font(.caption)
                        .foregroundStyle(AccessTheme.barrier)
                }
                .padding(.top, 2)
            }
        }
        .accessCard()
    }

    private func countList(_ items: [FactorFrequency]) -> some View {
        ForEach(items) { item in
            HStack(alignment: .firstTextBaseline, spacing: Space.s) {
                Image(systemName: item.kind.symbolName)
                    .foregroundStyle(item.kind == .barrier ? AccessTheme.barrier : AccessTheme.facilitator)
                    .accessibilityLabel(item.kind == .barrier ? "Difficult" : "Helped")
                VStack(alignment: .leading, spacing: Space.xxs) {
                    Text(item.label)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("Recorded \(item.count) \(item.count == 1 ? "time" : "times")")
                        .foregroundStyle(AccessTheme.secondaryText)
                }
                .font(.footnote)
            }
            .accessibilityElement(children: .combine)
        }
    }

    private var dependabilitySummaryCard: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            Text("Can the Help Be Counted On?")
                .font(.subheadline.weight(.semibold))

            ForEach(report.dependabilityBreakdown) { item in
                AccessibilityAdaptiveStack(spacing: Space.s, horizontalAlignment: .leading, verticalAlignment: .center) {
                    DependabilityBadge(dependability: item.dependability, compact: false)
                        .badgeWrapping()

                    Spacer(minLength: 4)

                    Text("\(item.count) recorded")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(AccessTheme.secondaryText)
                }
                .accessibilityElement(children: .combine)
            }

            Text("These count past visits. They don't promise the help will be there next time.")
                .font(.caption)
                .foregroundStyle(AccessTheme.secondaryText)
                .lineSpacing(1.5)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 2)
        }
        .accessCard()
    }
}

private struct PatternInsightRow: View {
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
        .padding(.vertical, Space.xs)
        .accessibilityElement(children: .combine)
    }
}

private extension GoalStatus {
    var tint: Color {
        switch self {
        case .achieved: return AccessTheme.facilitator
        case .active: return AccessTheme.primary
        case .paused: return AccessTheme.secondaryText
        }
    }
}

private struct GoalRow: View {
    let goal: FunctionalGoal

    var body: some View {
        AccessibilityAdaptiveStack(spacing: Space.s, verticalAlignment: .top) {
            HStack(alignment: .firstTextBaseline, spacing: Space.m) {
                Image(systemName: goal.status.symbolName)
                    .foregroundStyle(goal.status.tint)
                    .frame(minWidth: 24)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: Space.xs) {
                    Text(goal.title)
                        .font(.headline)
                    Text([goal.status.displayName, goal.relatedPlace?.name].compactMap { $0 }.joined(separator: " • "))
                        .font(.footnote)
                        .foregroundStyle(AccessTheme.secondaryText)
                }
                .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if goal.isSampleData {
                SampleDataBadge()
            }
        }
        .padding(.vertical, Space.xs)
        .accessibilityElement(children: .combine)
    }
}

struct GoalDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    let goal: FunctionalGoal

    @Query(sort: \Place.name) private var places: [Place]
    @State private var isDeleted = false
    @State private var showingEditSheet = false
    @State private var showingDeleteConfirmation = false
    @State private var saveErrorMessage: String?

    var body: some View {
        // A deleted record can't be read safely, so stop showing it while the screen closes.
        if isDeleted {
            Color(.systemGroupedBackground)
                .ignoresSafeArea()
        } else {
            RecordPage(record: goal) { details }
        }
    }

    private var details: some View {
        Form {
            Section {
                VStack(alignment: .leading, spacing: Space.s) {
                    Text(goal.title)
                        .font(.title3.bold())
                        .fixedSize(horizontal: false, vertical: true)
                    if goal.isSampleData {
                        SampleDataBadge()
                    }
                }
                .padding(.vertical, Space.xs)

                Picker("Status", selection: Binding(get: { goal.status }, set: { updateStatus($0) })) {
                    ForEach(GoalStatus.allCases) { status in
                        Label(status.displayName, systemImage: status.symbolName).tag(status)
                    }
                }
                .roomyPicker()
                if let place = goal.relatedPlace {
                    LabeledContent("Place", value: place.name)
                }
            }

            if !goal.preferredStrategy.isEmpty {
                Section("How I'll Do It") {
                    Text(goal.preferredStrategy)
                }
            }
            if !goal.rationale.isEmpty {
                Section("Why It Matters") {
                    Text(goal.rationale)
                }
            }
        }
        .navigationTitle("Goal")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    if !goal.isSampleData {
                        Button("Edit Goal", systemImage: "pencil") {
                            showingEditSheet = true
                        }
                    }
                    Button("Delete Goal", systemImage: "trash", role: .destructive) {
                        showingDeleteConfirmation = true
                    }
                } label: {
                    Label("Goal Options", systemImage: "ellipsis")
                }
            }
        }
        .sheet(isPresented: $showingEditSheet) {
            GoalSheet(places: places, editing: goal)
        }
        .alert("Delete This Goal?", isPresented: $showingDeleteConfirmation) {
            Button("Delete Goal", role: .destructive) { deleteGoal() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This cannot be undone. Your places and visits stay saved.")
        }
        .alert("Could Not Update Goal", isPresented: .init(
            get: { saveErrorMessage != nil },
            set: { if !$0 { saveErrorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(saveErrorMessage ?? "")
        }
    }

    private func updateStatus(_ status: GoalStatus) {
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
    }

    private func deleteGoal() {
        isDeleted = true
        do {
            modelContext.delete(goal)
            try modelContext.save()
            dismiss()
        } catch {
            modelContext.rollback()
            isDeleted = false
            saveErrorMessage = error.localizedDescription
        }
    }
}

/// Adds a goal, or edits one the person wrote.
private struct GoalSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    let places: [Place]

    private let editing: FunctionalGoal?

    @State private var title: String
    @State private var rationale: String
    @State private var preferredStrategy: String
    @State private var selectedPlaceID: UUID?
    @State private var saveErrorMessage: String?

    init(places: [Place], editing: FunctionalGoal? = nil) {
        self.places = places
        self.editing = editing
        _title = State(initialValue: editing?.title ?? "")
        _rationale = State(initialValue: editing?.rationale ?? "")
        _preferredStrategy = State(initialValue: editing?.preferredStrategy ?? "")
        _selectedPlaceID = State(initialValue: editing?.relatedPlace?.id)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Goal") {
                    PromptField("Goal (e.g., Enter the library comfortably)", text: $title)
                    PromptField("How you'll do it (optional)", text: $preferredStrategy, axis: .vertical)
                        .lineLimit(2...3)
                    PromptField("Why this matters (optional)", text: $rationale, axis: .vertical)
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
                        .roomyPicker()
                    }
                }
            }
            .navigationTitle(editing == nil ? "New Goal" : "Edit Goal")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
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

    private func save() {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let goal = editing ?? FunctionalGoal(title: trimmed, isSampleData: false)
        if editing == nil { modelContext.insert(goal) }
        goal.title = trimmed
        goal.rationale = rationale.trimmingCharacters(in: .whitespacesAndNewlines)
        goal.preferredStrategy = preferredStrategy.trimmingCharacters(in: .whitespacesAndNewlines)
        goal.relatedPlace = places.first { $0.id == selectedPlaceID }
        goal.updatedAt = Date()
        do {
            try modelContext.save()
            dismiss()
        } catch {
            modelContext.rollback()
            saveErrorMessage = error.localizedDescription
        }
    }
}
