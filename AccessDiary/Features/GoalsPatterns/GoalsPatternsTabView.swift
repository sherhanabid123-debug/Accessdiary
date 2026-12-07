import AccessDiaryCore
import Charts
import SwiftData
import SwiftUI

struct GoalsPatternsTabView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \FunctionalGoal.updatedAt, order: .reverse) private var goals: [FunctionalGoal]
    @Query(sort: \Visit.visitedAt, order: .reverse) private var visits: [Visit]
    @Query(sort: \Place.name) private var places: [Place]

    @State private var showingAddGoal = false

    private var report: InsightsReport {
        InsightsEngine.analyze(visits: visits)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    goalsSection
                    patternsSection
                }
                .padding()
            }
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

    private var goalsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Personal Functional Goals")
                    .font(.headline)
                Spacer()
                Button("New Goal") {
                    showingAddGoal = true
                }
                .font(.subheadline.weight(.semibold))
            }

            Text("Goals value participation, comfort, and effective strategies—whether independent, adapted, or supported.")
                .font(.caption)
                .foregroundStyle(.secondary)

            if goals.isEmpty {
                ContentUnavailableView(
                    "No Goals Added Yet",
                    systemImage: "target",
                    description: Text("Turn a recurring environmental barrier into a personal preparation or participation goal.")
                )
                .accessCard()
            } else {
                ForEach(goals) { goal in
                    GoalCard(goal: goal)
                }
            }
        }
    }

    private var patternsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Personal Patterns")
                .font(.headline)

            Text(report.confidenceNote)
                .font(.caption)
                .foregroundStyle(.secondary)

            if report.insights.isEmpty && report.topBarriers.isEmpty && report.topFacilitators.isEmpty {
                Text("Record a few visits to see which environmental features help or hinder most often.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .accessCard()
            } else {
                ForEach(report.insights) { insight in
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: insight.symbolName)
                            .font(.title3)
                            .foregroundStyle(color(for: insight.kind))
                            .accessibilityHidden(true)

                        VStack(alignment: .leading, spacing: 4) {
                            Text(insight.title)
                                .font(.subheadline.weight(.semibold))
                            Text(insight.explanation)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .accessCard()
                }

                if !report.topFacilitators.isEmpty || !report.topBarriers.isEmpty {
                    frequencyChartCard
                }

                dependabilitySummaryCard
            }
        }
    }

    private var frequencyChartCard: some View {
        let combined = Array((report.topFacilitators.prefix(3) + report.topBarriers.prefix(3)).prefix(6))
        return VStack(alignment: .leading, spacing: 10) {
            Text("Most Recorded Environmental Factors")
                .font(.subheadline.weight(.semibold))

            Chart(combined) { item in
                BarMark(
                    x: .value("Count", item.count),
                    y: .value("Factor", item.label)
                )
                .foregroundStyle(item.kind == .barrier ? AccessTheme.barrier : AccessTheme.facilitator)
                .annotation(position: .trailing) {
                    Text("\(item.count)")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
            }
            .chartXAxis(.hidden)
            .frame(height: CGFloat(max(combined.count, 1) * 38))
            .accessibilityLabel("Chart of most frequently recorded environmental barriers and facilitators")

            HStack(spacing: 16) {
                Label("Facilitator", systemImage: "circle.fill")
                    .font(.caption2)
                    .foregroundStyle(AccessTheme.facilitator)
                Label("Barrier", systemImage: "circle.fill")
                    .font(.caption2)
                    .foregroundStyle(AccessTheme.barrier)
            }
        }
        .accessCard()
    }

    private var dependabilitySummaryCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Facilitator Dependability Across Visits")
                .font(.subheadline.weight(.semibold))

            ForEach(report.dependabilityBreakdown) { item in
                HStack {
                    DependabilityBadge(dependability: item.dependability, compact: false)
                    Spacer()
                    Text("\(item.count) recorded")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .accessCard()
    }

    private func color(for kind: FactorKind?) -> Color {
        switch kind {
        case .barrier: return AccessTheme.barrier
        case .facilitator: return AccessTheme.facilitator
        case .none: return AccessTheme.uncertain
        }
    }
}

private struct GoalCard: View {
    @Environment(\.modelContext) private var modelContext
    let goal: FunctionalGoal

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top) {
                Label(goal.title, systemImage: goal.status.symbolName)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                Spacer()
                if goal.isSampleData {
                    SampleDataBadge()
                }
            }

            if let place = goal.relatedPlace {
                Label(place.name, systemImage: place.category.symbolName)
                    .font(.caption)
                    .foregroundStyle(AccessTheme.primary)
            }

            if !goal.preferredStrategy.isEmpty {
                Text("Strategy: \(goal.preferredStrategy)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if !goal.rationale.isEmpty {
                Text(goal.rationale)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Menu {
                ForEach(GoalStatus.allCases) { status in
                    Button {
                        goal.status = status
                        goal.updatedAt = Date()
                        try? modelContext.save()
                    } label: {
                        Label(status.displayName, systemImage: status.symbolName)
                    }
                }
                Divider()
                Button(role: .destructive) {
                    modelContext.delete(goal)
                    try? modelContext.save()
                } label: {
                    Label("Delete Goal", systemImage: "trash")
                }
            } label: {
                Label("Status: \(goal.status.displayName)", systemImage: "chevron.up.chevron.down")
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(AccessTheme.primarySoft, in: Capsule())
            }
            .frame(minHeight: 36)
        }
        .accessCard()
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
                        try? modelContext.save()
                        dismiss()
                    }
                    .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}
