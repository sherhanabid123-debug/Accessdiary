import AccessDiaryCore
import SwiftData
import SwiftUI

struct JourneyReplayView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var preferences

    let visit: Visit

    @State private var selectedStageIndex: Int = 0
    @State private var showsAllStages = false
    @State private var showingEditSheet = false
    @State private var showingDeleteConfirmation = false
    @State private var isDeleted = false
    @State private var deleteErrorMessage: String?
    @AccessibilityFocusState private var focusedStage: UUID?

    private var encounters: [Encounter] {
        visit.orderedEncounters
    }

    var body: some View {
        // A deleted record can't be read safely, so stop showing it while the screen closes.
        if isDeleted {
            Color(.systemGroupedBackground)
                .ignoresSafeArea()
        } else {
            RecordPage(record: visit) { visitContent }
        }
    }

    private var visitContent: some View {
        ScrollViewReader { scroller in
            ScrollView {
                VStack(alignment: .leading, spacing: Space.xl) {
                    visitHeaderCard

                    if encounters.isEmpty {
                        ContentUnavailableView(
                            "No Stages Recorded",
                            systemImage: "bookmark.slash",
                            description: Text("Nothing was recorded for this visit.")
                        )
                    } else if visit.isMultiStageJourney {
                        journeyPath(scroller)
                    } else if let encounter = encounters.first {
                        singleMomentCard(encounter)
                    }
                }
                .padding([.horizontal, .bottom], Space.l)
            }
            // A margin rather than padding, so an opened stage also stops clear of the title bar.
            .contentMargins(.top, Space.l, for: .scrollContent)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if visit.isMultiStageJourney && !showsAllStages {
                    stepControls(scroller)
                }
            }
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Visit")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if !visit.isSampleData {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button {
                            showingEditSheet = true
                        } label: {
                            Label("Edit Visit", systemImage: "pencil")
                        }
                        Button(role: .destructive) {
                            showingDeleteConfirmation = true
                        } label: {
                            Label("Delete Visit", systemImage: "trash")
                        }
                    } label: {
                        Label("Visit Options", systemImage: "ellipsis")
                    }
                }
            }
        }
        .sheet(isPresented: $showingEditSheet, onDismiss: {
            selectedStageIndex = min(selectedStageIndex, max(0, encounters.count - 1))
        }) {
            RecordExperienceSheet(editing: visit)
        }
        .alert("Delete This Visit?", isPresented: $showingDeleteConfirmation) {
            Button("Delete Visit", role: .destructive) { deleteVisit() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This permanently deletes the visit with its notes and photos. The place stays saved. This cannot be undone.")
        }
        .alert("Could Not Delete Visit", isPresented: .init(
            get: { deleteErrorMessage != nil },
            set: { if !$0 { deleteErrorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(deleteErrorMessage ?? "")
        }
    }

    private func deleteVisit() {
        isDeleted = true
        do {
            modelContext.delete(visit)
            try modelContext.save()
            dismiss()
        } catch {
            modelContext.rollback()
            isDeleted = false
            deleteErrorMessage = error.localizedDescription
        }
    }

    private var visitHeaderCard: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            // The badge moves below at very large text, or it squeezes the title.
            AccessibilityAdaptiveStack(spacing: Space.s, verticalAlignment: .top) {
                VStack(alignment: .leading, spacing: Space.xs) {
                    if let place = visit.place {
                        Label(place.name, systemImage: place.category.symbolName)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(AccessTheme.primary)
                    }
                    Text(visit.title)
                        .font(.title3.bold())
                    Text(visit.visitedAt.formatted(date: .abbreviated, time: .shortened))
                        .font(.subheadline)
                        .foregroundStyle(AccessTheme.secondaryText)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if visit.isSampleData {
                    SampleDataBadge()
                }
            }

            if !visit.mobilityAidSummary.isEmpty || visit.energyContext != .unspecified {
                Divider()
                AccessibilityAdaptiveStack(spacing: Space.m) {
                    if !visit.mobilityAidSummary.isEmpty {
                        Label(visit.mobilityAidSummary, systemImage: "figure.roll")
                            .font(.footnote.weight(.medium))
                            .foregroundStyle(.primary)
                    }
                    if visit.energyContext != .unspecified {
                        Label(visit.energyContext.displayName, systemImage: visit.energyContext.symbolName)
                            .font(.footnote.weight(.medium))
                            .foregroundStyle(AccessTheme.secondaryText)
                    }
                }
            }

            if !visit.contextNote.isEmpty {
                Text(visit.contextNote)
                    .font(.subheadline)
                    .foregroundStyle(AccessTheme.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessCard()
    }

    private func journeyPath(_ scroller: ScrollViewProxy) -> some View {
        VStack(alignment: .leading, spacing: Space.m) {
            AccessibilityAdaptiveStack(spacing: Space.s) {
                Text("Stage by Stage")
                    .font(.title3.bold())
                    .accessibilityAddTraits(.isHeader)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Button {
                    withAnimation(reduceMotion ? nil : AccessTheme.motion) {
                        showsAllStages.toggle()
                    }
                } label: {
                    Text(showsAllStages ? "One at a Time" : "Open All")
                        .font(.subheadline.weight(.semibold))
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityHint(showsAllStages ? "Opens one stage at a time." : "Shows the details of every stage.")
            }

            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(encounters.enumerated()), id: \.element.id) { index, encounter in
                    JourneyPathStage(
                        encounter: encounter,
                        position: index + 1,
                        total: encounters.count,
                        isOpen: showsAllStages || index == selectedStageIndex,
                        isReached: showsAllStages || index < selectedStageIndex
                    ) {
                        open(index, scroller)
                    }
                    .accessibilityFocused($focusedStage, equals: encounter.id)
                    .id(encounter.id)
                }
            }
            .accessCard()
        }
    }

    private func open(_ index: Int, _ scroller: ScrollViewProxy) {
        guard encounters.indices.contains(index) else { return }
        let id = encounters[index].id
        HapticsService.tap(enabled: preferences.hapticsEnabled)
        withAnimation(reduceMotion ? nil : AccessTheme.motion) {
            selectedStageIndex = index
            scroller.scrollTo(id, anchor: .top)
        }
        focusedStage = id
    }

    /// Stays above the tab bar, so moving along the journey never needs scrolling to find the button.
    private func stepControls(_ scroller: ScrollViewProxy) -> some View {
        let next = selectedStageIndex + 1
        let isAtEnd = next >= encounters.count
        return HStack(spacing: Space.m) {
            Button {
                open(selectedStageIndex - 1, scroller)
            } label: {
                Image(systemName: "chevron.up")
                    .font(.headline)
                    .frame(minWidth: 32, minHeight: 36)
            }
            .buttonStyle(.bordered)
            .disabled(selectedStageIndex == 0)
            .accessibilityLabel("Previous Stage")

            Button {
                open(isAtEnd ? 0 : next, scroller)
            } label: {
                Label(
                    isAtEnd ? "Start Again" : "Next: \(encounters[next].journeyStage.displayName)",
                    systemImage: isAtEnd ? "arrow.counterclockwise" : "chevron.down"
                )
                .labelStyle(CompactLabelStyle())
                .font(.headline)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity, minHeight: 36)
            }
            .buttonStyle(.borderedProminent)
            .tint(AccessTheme.primaryFill)
        }
        .buttonBorderShape(.capsule)
        // The bar covers the page, so it stops growing before it hides the stage being read.
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .padding(.horizontal, Space.l)
        .padding(.vertical, Space.s)
        .background(Color(.systemGroupedBackground))
    }

    private func singleMomentCard(_ encounter: Encounter) -> some View {
        VStack(alignment: .leading, spacing: Space.l) {
            VStack(alignment: .leading, spacing: Space.xs) {
                Label(encounter.journeyStage.displayName, systemImage: encounter.journeyStage.symbolName)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AccessTheme.primary)
                Text(encounter.activityAttempted)
                    .font(.headline)
                    .fixedSize(horizontal: false, vertical: true)
            }
            EncounterDetailsView(encounter: encounter)
        }
        .accessCard()
    }
}
