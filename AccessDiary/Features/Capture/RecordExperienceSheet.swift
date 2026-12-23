import AccessDiaryCore
import PhotosUI
import SwiftData
import SwiftUI

struct DraftPhoto: Identifiable {
    let id = UUID()
    var existingID: UUID?
    var imageData: Data
    var caption: String = ""
    var accessibilityDescription: String = ""
}

struct DraftEncounter: Identifiable {
    let id = UUID()
    /// Set when this draft came from a saved record, so editing keeps that record.
    var existingID: UUID?
    var journeyStage: JourneyStage
    var activityAttempted: String = ""
    var activityCategory: ActivityCategory = .enteringBuilding
    var outcome: EncounterOutcome = .completedWithDeviceOrFeature
    var factors: [DraftFactor] = []
    var photos: [DraftPhoto] = []
    var notes: String = ""
    var futureConsideration: String = ""
}

extension DraftEncounter {
    init(existing encounter: Encounter) {
        self.init(
            existingID: encounter.id,
            journeyStage: encounter.journeyStage,
            activityAttempted: encounter.activityAttempted,
            activityCategory: encounter.activityCategory,
            outcome: encounter.outcome,
            factors: encounter.factors.map {
                DraftFactor(
                    existingID: $0.id,
                    kind: $0.kind,
                    domain: $0.domain,
                    label: $0.label,
                    supportSource: $0.supportSource,
                    dependability: $0.dependability,
                    detail: $0.detail
                )
            },
            photos: encounter.photos.map {
                DraftPhoto(
                    existingID: $0.id,
                    imageData: $0.imageData,
                    caption: $0.caption,
                    accessibilityDescription: $0.accessibilityDescription
                )
            },
            notes: encounter.notes,
            futureConsideration: encounter.futureConsideration
        )
    }
}

struct RecordExperienceSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(AppPreferences.self) private var preferences

    @Query(sort: \Place.name) private var places: [Place]

    let preselectedPlace: Place?
    let editingVisit: Visit?

    @State private var isJourneyMode: Bool = false
    @State private var selectedPlaceID: UUID?
    @State private var creatingNewPlace: Bool = false
    @State private var newPlaceName: String = ""
    @State private var newPlaceCategory: PlaceCategory = .other

    @State private var visitTitle: String = ""
    @State private var visitedAt: Date = Date()
    @State private var mobilityAidSummary: String = ""
    @State private var energyContext: EnergyContext = .unspecified
    @State private var visitContextNote: String = ""
    @State private var isVisitContextExpanded: Bool = false

    @State private var stages: [DraftEncounter] = [
        DraftEncounter(journeyStage: .entrance)
    ]

    @State private var activeFactorStageID: UUID?
    @State private var initialFactorKind: FactorKind = .barrier
    @State private var showingFactorSheet: Bool = false

    @State private var activePhotoStageID: UUID?
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var isProcessingPhoto: Bool = false

    @State private var errorMessage: String?

    init(preselectedPlace: Place? = nil) {
        self.preselectedPlace = preselectedPlace
        self.editingVisit = nil
    }

    init(editing visit: Visit) {
        self.preselectedPlace = nil
        self.editingVisit = visit

        let drafts = visit.orderedEncounters.map(DraftEncounter.init(existing:))
        _stages = State(initialValue: drafts.isEmpty ? [DraftEncounter(journeyStage: .general)] : drafts)
        _isJourneyMode = State(initialValue: drafts.count > 1 || drafts.contains { $0.journeyStage != .general })
        _selectedPlaceID = State(initialValue: visit.place?.id)
        _visitTitle = State(initialValue: visit.title)
        _visitedAt = State(initialValue: visit.visitedAt)
        _mobilityAidSummary = State(initialValue: visit.mobilityAidSummary)
        _energyContext = State(initialValue: visit.energyContext)
        _visitContextNote = State(initialValue: visit.contextNote)
    }

    /// Switching a saved journey to Quick Moment would drop its other stages, so the choice is hidden.
    private var canChangeCaptureStyle: Bool {
        (editingVisit?.encounters.count ?? 0) <= 1
    }

    private var canSave: Bool {
        let hasPlace = creatingNewPlace
            ? !newPlaceName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            : (selectedPlaceID != nil)
        let hasValidStage = stages.contains { !$0.activityAttempted.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        // Clearing a saved stage's text must not silently delete it; stages are removed with the trash button.
        let savedStagesAreNamed = stages.allSatisfy {
            $0.existingID == nil || !$0.activityAttempted.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
        return hasPlace && hasValidStage && savedStagesAreNamed
    }

    var body: some View {
        NavigationStack {
            Form {
                if canChangeCaptureStyle {
                    modeSection
                }
                placeSection

                ForEach(Array(stages.enumerated()), id: \.element.id) { index, _ in
                    stageSection(index: index)
                }

                if isJourneyMode {
                    Section {
                        Button {
                            let nextStage = suggestedNextStage()
                            stages.append(DraftEncounter(journeyStage: nextStage))
                        } label: {
                            Label("Add Another Journey Stage", systemImage: "plus.circle.fill")
                                .font(.headline)
                                .frame(maxWidth: .infinity, minHeight: 44)
                        }
                    }
                }

                visitContextSection
            }
            .navigationTitle(editingVisit == nil ? "Record Experience" : "Edit Visit")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { saveVisit() }
                        .fontWeight(.semibold)
                        .disabled(!canSave || isProcessingPhoto)
                }
            }
            .onAppear {
                guard editingVisit == nil else { return }
                isJourneyMode = (preferences.defaultCaptureMode == .journey)
                if mobilityAidSummary.isEmpty {
                    mobilityAidSummary = preferences.defaultMobilityContext
                }
                if let preselectedPlace {
                    selectedPlaceID = preselectedPlace.id
                } else if selectedPlaceID == nil {
                    let selection = Self.defaultPlaceSelection(from: places)
                    selectedPlaceID = selection.selectedPlaceID
                    creatingNewPlace = selection.creatingNewPlace
                }
                if !isJourneyMode && stages.count == 1 {
                    stages[0].journeyStage = .general
                }
            }
            .onChange(of: isJourneyMode) { _, journey in
                if !journey, let first = stages.first {
                    var updated = first
                    updated.journeyStage = .general
                    stages = [updated]
                } else if journey, stages.count == 1, stages[0].journeyStage == .general {
                    stages[0].journeyStage = .entrance
                }
            }
            .onChange(of: selectedPhotoItem) { _, newItem in
                guard let newItem, let targetID = activePhotoStageID else { return }
                Task {
                    isProcessingPhoto = true
                    defer { isProcessingPhoto = false }
                    if let raw = try? await newItem.loadTransferable(type: Data.self),
                       let compressed = await ImageProcessingService.compressJPEGData(from: raw),
                       let idx = stages.firstIndex(where: { $0.id == targetID }) {
                        stages[idx].photos.append(DraftPhoto(imageData: compressed))
                    }
                    selectedPhotoItem = nil
                }
            }
            .sheet(isPresented: $showingFactorSheet) {
                FactorPickerSheet(initialKind: initialFactorKind) { factor in
                    if let id = activeFactorStageID,
                       let idx = stages.firstIndex(where: { $0.id == id }) {
                        stages[idx].factors.append(factor)
                    }
                }
            }
            .alert("Could Not Save Experience", isPresented: .init(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
        }
    }

    private var modeSection: some View {
        Section {
            Picker("Capture Style", selection: $isJourneyMode) {
                Text("Quick Moment").tag(false)
                Text("Multi-Stage Journey").tag(true)
            }
            .pickerStyle(.segmented)

            Text(isJourneyMode
                 ? "Connect stages like Parking → Entrance → Rest Area → Exit for Journey Replay."
                 : "Record one thing that was difficult, or that helped.")
                .font(.footnote)
                .foregroundStyle(AccessTheme.secondaryText)
        }
    }

    private var placeSection: some View {
        Section("Place") {
            if !places.isEmpty {
                Toggle("Add a New Place", isOn: $creatingNewPlace)
            }

            if creatingNewPlace || places.isEmpty {
                TextField("Place name (e.g., Central Station)", text: $newPlaceName)
                Picker("Category", selection: $newPlaceCategory) {
                    ForEach(PlaceCategory.allCases) { category in
                        Label(category.displayName, systemImage: category.symbolName).tag(category)
                    }
                }
            } else {
                Picker("Saved Place", selection: $selectedPlaceID) {
                    ForEach(places) { place in
                        Text(place.name).tag(Optional(place.id))
                    }
                }
            }
        }
    }

    private var visitContextSummary: String {
        var parts: [String] = []
        let trimmedTitle = visitTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedTitle.isEmpty {
            parts.append(trimmedTitle)
        }
        let trimmedAid = mobilityAidSummary.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedAid.isEmpty {
            parts.append(trimmedAid)
        }
        if energyContext != .unspecified {
            parts.append(energyContext.displayName)
        }
        if parts.isEmpty {
            return "Label, date & time, equipment, energy, conditions"
        }
        return parts.joined(separator: " • ")
    }

    private var visitContextSection: some View {
        Section {
            DisclosureGroup(
                isExpanded: Binding(
                    get: { isVisitContextExpanded },
                    set: { newValue in
                        if reduceMotion {
                            isVisitContextExpanded = newValue
                        } else {
                            withAnimation(AccessTheme.motion) {
                                isVisitContextExpanded = newValue
                            }
                        }
                    }
                )
            ) {
                TextField("Visit label (e.g., Tuesday clinic visit)", text: $visitTitle)
                DatePicker("Date", selection: $visitedAt, displayedComponents: [.date, .hourAndMinute])
                TextField("Equipment or mobility aid used (e.g., KAFOs + cane)", text: $mobilityAidSummary)
                Picker("Energy Context", selection: $energyContext) {
                    ForEach(EnergyContext.allCases) { item in
                        Label(item.displayName, systemImage: item.symbolName).tag(item)
                    }
                }
                TextField("Surrounding conditions (weather, crowds, timing)", text: $visitContextNote, axis: .vertical)
                    .lineLimit(1...3)
            } label: {
                VStack(alignment: .leading, spacing: Space.xs) {
                    Text("Visit Context (Optional)")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                    Text(visitContextSummary)
                        .font(.footnote)
                        .foregroundStyle(AccessTheme.secondaryText)
                        .lineLimit(2)
                }
                .padding(.vertical, 2)
                .accessibilityElement(children: .combine)
                .accessibilityHint("Expands optional visit label, date, equipment, energy, and conditions fields.")
            }
        }
    }

    @ViewBuilder
    private func stageSection(index: Int) -> some View {
        let stageID = stages[index].id
        Section {
            if isJourneyMode {
                HStack {
                    Picker("Stage", selection: $stages[index].journeyStage) {
                        ForEach(JourneyStage.allCases) { stage in
                            Label(stage.displayName, systemImage: stage.symbolName).tag(stage)
                        }
                    }

                    if stages.count > 1 {
                        HStack(spacing: Space.xs) {
                            Button {
                                stages.swapAt(index, index - 1)
                            } label: {
                                Image(systemName: "arrow.up.circle")
                                    .frame(minWidth: 44, minHeight: 44)
                            }
                            .disabled(index == 0)
                            .accessibilityLabel("Move stage up")

                            Button {
                                stages.swapAt(index, index + 1)
                            } label: {
                                Image(systemName: "arrow.down.circle")
                                    .frame(minWidth: 44, minHeight: 44)
                            }
                            .disabled(index == stages.count - 1)
                            .accessibilityLabel("Move stage down")

                            Button(role: .destructive) {
                                stages.remove(at: index)
                            } label: {
                                Image(systemName: "trash.circle")
                                    .frame(minWidth: 44, minHeight: 44)
                            }
                            .accessibilityLabel("Remove stage")
                        }
                        .buttonStyle(.borderless)
                    }
                }
            }

            TextField("What were you trying to do? (Required)", text: $stages[index].activityAttempted, axis: .vertical)
                .lineLimit(1...3)

            Picker("Activity Area", selection: $stages[index].activityCategory) {
                ForEach(ActivityCategory.allCases) { category in
                    Label(category.displayName, systemImage: category.symbolName).tag(category)
                }
            }

            Picker("What Happened?", selection: $stages[index].outcome) {
                ForEach(EncounterOutcome.allCases) { outcome in
                    Label(outcome.displayName, systemImage: outcome.symbolName).tag(outcome)
                }
            }

            if stages[index].outcome == .completedWithHumanSupport {
                Label("Remember to note the person's help as a facilitator below so AccessDiary flags whether it may be available next time.", systemImage: "info.circle.fill")
                    .font(.footnote)
                    .foregroundStyle(AccessTheme.uncertain)
            }

            VStack(alignment: .leading, spacing: Space.s) {
                Text("What made it difficult or helped?")
                    .font(.footnote)
                    .foregroundStyle(AccessTheme.secondaryText)

                // Factors list
                ForEach(stages[index].factors) { factor in
                    FactorChipView(
                        kind: factor.kind,
                        label: factor.label,
                        domain: factor.domain,
                        dependability: factor.dependability
                    ) {
                        stages[index].factors.removeAll { $0.id == factor.id }
                    }
                }

                AccessibilityAdaptiveStack(spacing: Space.m) {
                    Button {
                        activeFactorStageID = stageID
                        initialFactorKind = .barrier
                        showingFactorSheet = true
                    } label: {
                        Label("Add Barrier", systemImage: "exclamationmark.triangle")
                            .labelStyle(CompactLabelStyle())
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.bordered)
                    .tint(AccessTheme.barrier)

                    Button {
                        activeFactorStageID = stageID
                        initialFactorKind = .facilitator
                        showingFactorSheet = true
                    } label: {
                        Label("Add Facilitator", systemImage: "hand.thumbsup")
                            .labelStyle(CompactLabelStyle())
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.bordered)
                    .tint(AccessTheme.facilitator)
                }
            }
            .padding(.vertical, 2)

            // Photos
            ForEach(Array(stages[index].photos.enumerated()), id: \.element.id) { photoIndex, photo in
                VStack(alignment: .leading, spacing: Space.s) {
                    if let uiImage = UIImage(data: photo.imageData) {
                        Image(uiImage: uiImage)
                            .resizable()
                            .scaledToFill()
                            .frame(maxHeight: 150)
                            .clipShape(RoundedRectangle(cornerRadius: AccessTheme.innerCornerRadius))
                            .accessibilityLabel(
                                photo.accessibilityDescription.isEmpty
                                ? (photo.caption.isEmpty ? "Attached environmental photo" : photo.caption)
                                : photo.accessibilityDescription
                            )
                    }
                    TextField("Caption (optional)", text: $stages[index].photos[photoIndex].caption)
                    TextField("Photo description for VoiceOver", text: $stages[index].photos[photoIndex].accessibilityDescription)
                        .font(.footnote)
                    Button("Remove Photo", role: .destructive) {
                        stages[index].photos.remove(at: photoIndex)
                    }
                    .font(.footnote)
                }
            }

            PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                Label(isProcessingPhoto ? "Processing Photo..." : "Attach Photo from Library", systemImage: "photo.badge.plus")
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            }
            .simultaneousGesture(TapGesture().onEnded {
                activePhotoStageID = stageID
            })

            TextField("Notes about what happened", text: $stages[index].notes, axis: .vertical)
                .lineLimit(2...4)

            TextField("What to remember before next time", text: $stages[index].futureConsideration, axis: .vertical)
                .lineLimit(1...3)
        } header: {
            Text(isJourneyMode ? "Stage \(index + 1): \(stages[index].journeyStage.displayName)" : "Experience Details")
        }
    }

    private func suggestedNextStage() -> JourneyStage {
        let sequence: [JourneyStage] = [.parking, .pathway, .entrance, .interior, .activityArea, .restArea, .exit]
        let used = Set(stages.map(\.journeyStage))
        return sequence.first(where: { !used.contains($0) }) ?? .activityArea
    }

    static func defaultPlaceSelection(from places: [Place]) -> (selectedPlaceID: UUID?, creatingNewPlace: Bool) {
        if let latestPersonal = places
            .filter({ !$0.isSampleData })
            .max(by: { $0.updatedAt < $1.updatedAt }) {
            return (latestPersonal.id, false)
        }
        return (places.first?.id, true)
    }

    private func saveVisit() {
        do {
            let targetPlace: Place
            if creatingNewPlace || places.isEmpty {
                let name = newPlaceName.trimmingCharacters(in: .whitespacesAndNewlines)
                let place = Place(name: name, category: newPlaceCategory, isSampleData: false)
                modelContext.insert(place)
                targetPlace = place
            } else if let selectedPlaceID,
                      let found = places.first(where: { $0.id == selectedPlaceID }) {
                found.updatedAt = Date()
                targetPlace = found
            } else {
                errorMessage = "Please select or create a place."
                return
            }

            let resolvedTitle = visitTitle.trimmingCharacters(in: .whitespacesAndNewlines)
            let fallbackTitle = stages.first?.activityAttempted.trimmingCharacters(in: .whitespacesAndNewlines) ?? "Recorded Visit"

            let visit: Visit
            if let editingVisit {
                visit = editingVisit
                visit.place = targetPlace
            } else {
                visit = Visit(place: targetPlace, title: "")
                modelContext.insert(visit)
            }
            visit.visitedAt = visitedAt
            visit.title = resolvedTitle.isEmpty ? fallbackTitle : resolvedTitle
            visit.contextNote = visitContextNote.trimmingCharacters(in: .whitespacesAndNewlines)
            visit.mobilityAidSummary = mobilityAidSummary.trimmingCharacters(in: .whitespacesAndNewlines)
            visit.energyContext = energyContext

            Self.apply(stages, to: visit, in: modelContext)

            try modelContext.save()
            HapticsService.success(enabled: preferences.hapticsEnabled)
            dismiss()
        } catch {
            modelContext.rollback()
            errorMessage = error.localizedDescription
        }
    }

    /// Writes the drafts to a visit: updates records that already exist, adds new ones, and deletes removed ones.
    static func apply(_ drafts: [DraftEncounter], to visit: Visit, in context: ModelContext) {
        let namedDrafts = drafts.filter {
            !$0.activityAttempted.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
        let existingEncounters = visit.encounters
        let keptEncounterIDs = Set(namedDrafts.compactMap(\.existingID))
        for encounter in existingEncounters where !keptEncounterIDs.contains(encounter.id) {
            context.delete(encounter)
        }

        for (index, draft) in namedDrafts.enumerated() {
            let encounter: Encounter
            if let existing = existingEncounters.first(where: { $0.id == draft.existingID }) {
                encounter = existing
            } else {
                encounter = Encounter(visit: visit, activityAttempted: "")
                context.insert(encounter)
            }
            encounter.stageOrder = index
            encounter.journeyStage = draft.journeyStage
            encounter.activityAttempted = draft.activityAttempted.trimmingCharacters(in: .whitespacesAndNewlines)
            encounter.activityCategory = draft.activityCategory
            encounter.outcome = draft.outcome
            encounter.notes = draft.notes.trimmingCharacters(in: .whitespacesAndNewlines)
            encounter.futureConsideration = draft.futureConsideration.trimmingCharacters(in: .whitespacesAndNewlines)
            encounter.recordedAt = visit.visitedAt

            let keptFactorIDs = Set(draft.factors.compactMap(\.existingID))
            for factor in encounter.factors where !keptFactorIDs.contains(factor.id) {
                context.delete(factor)
            }
            for factor in draft.factors where factor.existingID == nil {
                context.insert(EnvironmentFactor(
                    encounter: encounter,
                    kind: factor.kind,
                    domain: factor.domain,
                    label: factor.label,
                    supportSource: factor.supportSource,
                    dependability: factor.dependability,
                    detail: factor.detail
                ))
            }

            let existingPhotos = encounter.photos
            let keptPhotoIDs = Set(draft.photos.compactMap(\.existingID))
            for photo in existingPhotos where !keptPhotoIDs.contains(photo.id) {
                context.delete(photo)
            }
            for photo in draft.photos {
                let caption = photo.caption.trimmingCharacters(in: .whitespacesAndNewlines)
                let description = photo.accessibilityDescription.trimmingCharacters(in: .whitespacesAndNewlines)
                if let existing = existingPhotos.first(where: { $0.id == photo.existingID }) {
                    existing.caption = caption
                    existing.accessibilityDescription = description
                } else {
                    context.insert(PhotoEvidence(
                        encounter: encounter,
                        imageData: photo.imageData,
                        caption: caption,
                        accessibilityDescription: description
                    ))
                }
            }
        }
    }
}
