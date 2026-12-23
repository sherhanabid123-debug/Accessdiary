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
    @State private var showOverviewList: Bool = false
    @State private var showingEditSheet = false
    @State private var showingDeleteConfirmation = false
    @State private var isDeleted = false
    @State private var deleteErrorMessage: String?

    private var encounters: [Encounter] {
        visit.orderedEncounters
    }

    private var activeEncounter: Encounter? {
        guard encounters.indices.contains(selectedStageIndex) else { return encounters.first }
        return encounters[selectedStageIndex]
    }

    var body: some View {
        // A deleted record can't be read safely, so stop showing it while the screen closes.
        if isDeleted {
            Color(.systemGroupedBackground)
                .ignoresSafeArea()
        } else {
            visitContent
        }
    }

    private var visitContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.l) {
                visitHeaderCard

                if encounters.isEmpty {
                    ContentUnavailableView(
                        "No Stages Recorded",
                        systemImage: "bookmark.slash",
                        description: Text("This visit does not have any activity moments yet.")
                    )
                } else {
                    if visit.isMultiStageJourney {
                        replayControlsHeader
                    }

                    if showOverviewList && visit.isMultiStageJourney {
                        allStagesOverview
                    } else if let encounter = activeEncounter {
                        stageDetailCard(encounter, index: selectedStageIndex, total: encounters.count)
                        if visit.isMultiStageJourney {
                            previousNextControls
                        }
                    }
                }
            }
            .padding()
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(visit.isMultiStageJourney ? "Journey Replay" : "Experience Record")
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
            Text("This permanently deletes the visit with its barriers, facilitators, photos, and notes. The place stays saved. This cannot be undone.")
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
            HStack(alignment: .top) {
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
                Spacer()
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

    private var replayControlsHeader: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            HStack {
                Text("Journey Stages (\(encounters.count))")
                    .font(.title3.bold())
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Button(showOverviewList ? "Step-by-Step" : "View All") {
                    withAnimation(reduceMotion ? nil : AccessTheme.motion) {
                        showOverviewList.toggle()
                    }
                }
                .font(.subheadline.weight(.semibold))
                .frame(minHeight: 44)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: Space.s) {
                    ForEach(Array(encounters.enumerated()), id: \.element.id) { idx, enc in
                        let isSelected = idx == selectedStageIndex && !showOverviewList
                        Button {
                            HapticsService.tap(enabled: preferences.hapticsEnabled)
                            withAnimation(reduceMotion ? nil : AccessTheme.motion) {
                                selectedStageIndex = idx
                                showOverviewList = false
                            }
                        } label: {
                            HStack(spacing: Space.s) {
                                Text("\(idx + 1).")
                                    .fontWeight(.bold)
                                Image(systemName: enc.journeyStage.symbolName)
                                Text(enc.journeyStage.displayName)
                            }
                            .font(.footnote.weight(.semibold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 10)
                            .foregroundStyle(isSelected ? .white : .primary)
                            .background(
                                isSelected ? AccessTheme.primary : Color(.secondarySystemGroupedBackground),
                                in: Capsule()
                            )
                            .overlay(
                                Capsule().strokeBorder(Color(.separator).opacity(0.35), lineWidth: isSelected ? 0 : 1)
                            )
                        }
                        .frame(minHeight: 44)
                        .accessibilityLabel("Stage \(idx + 1): \(enc.journeyStage.displayName)")
                        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
                    }
                }
                .padding(.vertical, Space.xxs)
            }
            .scrollClipDisabled()
        }
    }

    @ViewBuilder
    private func stageDetailCard(_ encounter: Encounter, index: Int, total: Int) -> some View {
        VStack(alignment: .leading, spacing: Space.l) {
            HStack {
                Label(
                    total > 1 ? "Stage \(index + 1) of \(total) • \(encounter.journeyStage.displayName)" : encounter.journeyStage.displayName,
                    systemImage: encounter.journeyStage.symbolName
                )
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AccessTheme.primary)
                Spacer()
            }

            Text(encounter.activityAttempted)
                .font(.title3.weight(.semibold))
                .fixedSize(horizontal: false, vertical: true)

            OutcomeBadge(outcome: encounter.outcome)

            if !encounter.barriers.isEmpty {
                VStack(alignment: .leading, spacing: Space.s) {
                    Text("Barriers Encountered")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AccessTheme.barrier)
                    ForEach(encounter.barriers) { factor in
                        FactorChipView(
                            kind: .barrier,
                            label: factor.label,
                            domain: factor.domain,
                            dependability: nil
                        )
                    }
                }
            }

            if !encounter.facilitators.isEmpty {
                VStack(alignment: .leading, spacing: Space.s) {
                    Text("What Helped & Support Dependability")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AccessTheme.facilitator)
                    ForEach(encounter.facilitators) { factor in
                        FactorChipView(
                            kind: .facilitator,
                            label: factor.label,
                            domain: factor.domain,
                            dependability: factor.dependability
                        )
                    }
                }
            }

            if !encounter.photos.isEmpty {
                VStack(alignment: .leading, spacing: Space.m) {
                    Text("Environmental Photos")
                        .font(.subheadline.weight(.semibold))
                    ForEach(encounter.photos) { photo in
                        if let uiImage = UIImage(data: photo.imageData) {
                            VStack(alignment: .leading, spacing: Space.s) {
                                Image(uiImage: uiImage)
                                    .resizable()
                                    .scaledToFit()
                                    .frame(maxWidth: .infinity, maxHeight: 220)
                                    .clipShape(RoundedRectangle(cornerRadius: AccessTheme.innerCornerRadius, style: .continuous))
                                    .accessibilityLabel(
                                        photo.accessibilityDescription.isEmpty
                                        ? (photo.caption.isEmpty ? "Environmental photo" : photo.caption)
                                        : photo.accessibilityDescription
                                    )
                                if !photo.caption.isEmpty {
                                    Text(photo.caption)
                                        .font(.footnote.weight(.medium))
                                        .foregroundStyle(AccessTheme.secondaryText)
                                }
                            }
                        }
                    }
                }
            }

            if !encounter.notes.isEmpty {
                VStack(alignment: .leading, spacing: Space.xs) {
                    Text("Personal Notes")
                        .font(.subheadline.weight(.semibold))
                    Text(encounter.notes)
                        .font(.body)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            if !encounter.futureConsideration.isEmpty {
                HStack(alignment: .top, spacing: Space.m) {
                    Image(systemName: "lightbulb.fill")
                        .foregroundStyle(AccessTheme.uncertain)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: Space.xxs) {
                        Text("Remember for Next Time")
                            .font(.footnote.weight(.bold))
                            .foregroundStyle(AccessTheme.uncertain)
                        Text(encounter.futureConsideration)
                            .font(.subheadline)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(Space.m)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(AccessTheme.uncertainSoft, in: RoundedRectangle(cornerRadius: AccessTheme.innerCornerRadius, style: .continuous))
            }
        }
        .accessCard()
    }

    private var previousNextControls: some View {
        AccessibilityAdaptiveStack(spacing: Space.m) {
            Button {
                HapticsService.tap(enabled: preferences.hapticsEnabled)
                withAnimation(reduceMotion ? nil : AccessTheme.motion) {
                    selectedStageIndex = max(0, selectedStageIndex - 1)
                }
            } label: {
                Label("Previous Stage", systemImage: "chevron.left")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: AccessTheme.minTouchTarget)
            }
            .buttonStyle(.bordered)
            .disabled(selectedStageIndex == 0)

            Button {
                HapticsService.tap(enabled: preferences.hapticsEnabled)
                withAnimation(reduceMotion ? nil : AccessTheme.motion) {
                    selectedStageIndex = min(encounters.count - 1, selectedStageIndex + 1)
                }
            } label: {
                Label("Next Stage", systemImage: "chevron.right")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: AccessTheme.minTouchTarget)
            }
            .buttonStyle(.borderedProminent)
            .disabled(selectedStageIndex >= encounters.count - 1)
        }
    }

    private var allStagesOverview: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            ForEach(Array(encounters.enumerated()), id: \.element.id) { idx, enc in
                stageDetailCard(enc, index: idx, total: encounters.count)
            }
        }
    }
}
