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
    /// Starts unanswered, so skipping the question never saves an answer the person didn't give.
    var outcome: EncounterOutcome = .notRecorded
    var factors: [DraftFactor] = []
    var photos: [DraftPhoto] = []
    var notes: String = ""
    var futureConsideration: String = ""
}

extension DraftEncounter {
    var isDescribed: Bool {
        !activityAttempted.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var hasOptionalDetails: Bool {
        !photos.isEmpty || !notes.isEmpty || !futureConsideration.isEmpty
    }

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

/// The stage a new photo belongs to.
private struct CameraRequest: Identifiable {
    let id: UUID
}

/// Which stage something is being added to, and whether it helped or was difficult.
private struct FactorRequest: Identifiable {
    let id = UUID()
    let stageID: UUID
    let kind: FactorKind
    let existing: [DraftFactor]
}

struct RecordExperienceSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(AppPreferences.self) private var preferences

    @Query(sort: \Place.name) private var places: [Place]
    @State private var hasSetStartingValues = false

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
    /// Stages whose optional fields are open.
    @State private var expandedStageIDs: Set<UUID> = []

    @State private var stages: [DraftEncounter] = [
        DraftEncounter(journeyStage: .entrance)
    ]

    @State private var factorRequest: FactorRequest?
    @State private var factorBeingEdited: DraftFactor?

    @State private var activePhotoStageID: UUID?
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var showingPhotoLibrary = false
    @State private var isProcessingPhoto: Bool = false
    @State private var cameraRequest: CameraRequest?
    @State private var showingCameraAccessAlert = false
    @State private var showingPhotoError = false

    @State private var showingBlankStageAlert = false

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
        // What was already written must be visible when editing.
        _expandedStageIDs = State(initialValue: Set(drafts.filter(\.hasOptionalDetails).map(\.id)))
        _isJourneyMode = State(initialValue: drafts.count > 1 || drafts.contains { $0.journeyStage != .general })
        _selectedPlaceID = State(initialValue: visit.place?.id)
        _visitTitle = State(initialValue: visit.title)
        _visitedAt = State(initialValue: visit.visitedAt)
        _mobilityAidSummary = State(initialValue: visit.mobilityAidSummary)
        _energyContext = State(initialValue: visit.energyContext)
        _visitContextNote = State(initialValue: visit.contextNote)
    }

    /// Switching a saved journey to One Moment would drop its other stages, so the choice is hidden.
    private var canChangeCaptureStyle: Bool {
        (editingVisit?.encounters.count ?? 0) <= 1
    }

    private var canSave: Bool {
        let hasPlace = creatingNewPlace
            ? !newPlaceName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            : (selectedPlaceID != nil)
        let hasValidStage = stages.contains(where: \.isDescribed)
        // Clearing a saved stage's text must not silently delete it; stages are removed with the trash button.
        let savedStagesAreNamed = stages.allSatisfy {
            $0.existingID == nil || $0.isDescribed
        }
        return hasPlace && hasValidStage && savedStagesAreNamed
    }

    /// "Stage 2" or "Stages 2 and 3", for stages that would be left out when saving.
    static func blankStageTitle(for stages: [DraftEncounter]) -> String? {
        let numbers = stages.indices.filter { !stages[$0].isDescribed }.map { String($0 + 1) }
        guard !numbers.isEmpty else { return nil }
        let list = numbers.formatted(.list(type: .and).locale(Locale(identifier: "en_US")))
        return numbers.count == 1 ? "Stage \(list) Has No Description" : "Stages \(list) Have No Description"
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
                            let nextStage = Self.suggestedStage(after: stages.map(\.journeyStage))
                            stages.append(DraftEncounter(journeyStage: nextStage))
                        } label: {
                            Label("Add Next Stage", systemImage: "plus.circle.fill")
                                .font(.headline)
                                .frame(maxWidth: .infinity, minHeight: 44)
                        }
                    }
                }

                visitContextSection
            }
            .navigationTitle(editingVisit == nil ? "Record a Visit" : "Edit Visit")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        if Self.blankStageTitle(for: stages) == nil {
                            saveVisit()
                        } else {
                            showingBlankStageAlert = true
                        }
                    }
                        .fontWeight(.semibold)
                        .disabled(!canSave || isProcessingPhoto)
                }
            }
            .onAppear {
                // Returning from a choice shown as its own page counts as appearing again. Starting values
                // must only be set once, or they would replace what the person has entered.
                guard editingVisit == nil, !hasSetStartingValues else { return }
                hasSetStartingValues = true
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
            .scrollDismissesKeyboard(.immediately)
            .photosPicker(isPresented: $showingPhotoLibrary, selection: $selectedPhotoItem, matching: .images)
            .onChange(of: selectedPhotoItem) { _, newItem in
                guard let newItem, let targetID = activePhotoStageID else { return }
                selectedPhotoItem = nil
                Task {
                    isProcessingPhoto = true
                    let raw = try? await newItem.loadTransferable(type: Data.self)
                    await addPhoto(raw, toStage: targetID)
                }
            }
            .fullScreenCover(item: $cameraRequest) { request in
                CameraPicker { data in
                    isProcessingPhoto = true
                    Task { await addPhoto(data, toStage: request.id) }
                }
                .ignoresSafeArea()
            }
            .alert("Camera Access Is Off", isPresented: $showingCameraAccessAlert) {
                Button("Open Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("To take photos here, turn on Camera for AccessDiary in Settings. You can still choose a photo from your library.")
            }
            .alert("Could Not Add Photo", isPresented: $showingPhotoError) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Please try again, or choose a different photo.")
            }
            .alert(Self.blankStageTitle(for: stages) ?? "", isPresented: $showingBlankStageAlert) {
                Button("Keep Editing", role: .cancel) {}
                Button("Save Anyway", role: .destructive) { saveVisit() }
            } message: {
                Text("A stage is saved only if you fill in \u{201C}What were you trying to do?\u{201D} Without that, anything you added to it is lost.")
            }
            // Passing the request itself, because separate state could still hold the previous kind when the sheet opens.
            .sheet(item: $factorRequest) { request in
                FactorPickerSheet(kind: request.kind, existing: request.existing) { chosen in
                    if let idx = stages.firstIndex(where: { $0.id == request.stageID }) {
                        stages[idx].factors = stages[idx].factors.filter { $0.kind != request.kind } + chosen
                    }
                }
            }
            .sheet(item: $factorBeingEdited) { factor in
                FactorEditSheet(factor: factor) { edited in
                    for stage in stages.indices {
                        if let index = stages[stage].factors.firstIndex(where: { $0.id == edited.id }) {
                            stages[stage].factors[index] = edited
                        }
                    }
                }
            }
            .alert("Could Not Save Visit", isPresented: .init(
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
            Picker("What to Record", selection: $isJourneyMode) {
                Text("One Moment").tag(false)
                Text("Whole Visit").tag(true)
            }
            .pickerStyle(.segmented)

            Text(isJourneyMode
                 ? "Go stage by stage, such as parking, entrance, then exit."
                 : "Record one moment: what was difficult, and what helped.")
                .font(.footnote)
                .foregroundStyle(AccessTheme.secondaryText)
        }
    }

    private var placeSection: some View {
        Section {
            if !places.isEmpty {
                Picker("Where", selection: Binding<UUID?>(
                    get: { creatingNewPlace ? nil : selectedPlaceID },
                    set: { choice in
                        creatingNewPlace = choice == nil
                        if let choice { selectedPlaceID = choice }
                    }
                )) {
                    Text("New Place").tag(UUID?.none)
                    ForEach(places) { place in
                        Text(place.name).tag(Optional(place.id))
                    }
                }
                .roomyPicker()
            }

            if creatingNewPlace || places.isEmpty {
                PromptField("Name of the place", text: $newPlaceName)
                Picker("Kind of Place", selection: $newPlaceCategory) {
                    ForEach(PlaceCategory.allCases) { category in
                        Label(category.displayName, systemImage: category.symbolName).tag(category)
                    }
                }
                .roomyPicker()
            }

            DatePicker("When", selection: $visitedAt, displayedComponents: [.date, .hourAndMinute])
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
            return "Title, equipment, energy, conditions"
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
                PromptField("Title (e.g., Tuesday clinic visit)", text: $visitTitle)
                PromptField("Equipment used (e.g., cane)", text: $mobilityAidSummary)
                Picker("Energy", selection: $energyContext) {
                    ForEach(EnergyContext.allCases) { item in
                        Label(item.displayName, systemImage: item.symbolName).tag(item)
                    }
                }
                .roomyPicker()
                PromptField("Conditions (e.g., rain, crowds)", text: $visitContextNote, axis: .vertical)
                    .lineLimit(1...3)
            } label: {
                VStack(alignment: .leading, spacing: Space.xs) {
                    Text("About This Visit (Optional)")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                    Text(visitContextSummary)
                        .font(.footnote)
                        .foregroundStyle(AccessTheme.secondaryText)
                        .lineLimit(2)
                }
                .padding(.vertical, 2)
                .accessibilityElement(children: .combine)
                .accessibilityHint("Shows optional title, equipment, energy, and conditions fields.")
            }
        }
    }

    private func stagePicker(index: Int) -> some View {
        Picker("Stage", selection: $stages[index].journeyStage) {
            ForEach(JourneyStage.allCases) { stage in
                Label(stage.displayName, systemImage: stage.symbolName).tag(stage)
            }
        }
    }

    @ViewBuilder
    private func stageOptions(index: Int) -> some View {
        if stages.count > 1 {
            Menu {
                Button("Move Up", systemImage: "arrow.up") {
                    stages.swapAt(index, index - 1)
                }
                .disabled(index == 0)
                Button("Move Down", systemImage: "arrow.down") {
                    stages.swapAt(index, index + 1)
                }
                .disabled(index == stages.count - 1)
                Button("Remove Stage", systemImage: "trash", role: .destructive) {
                    stages.remove(at: index)
                }
            } label: {
                Image(systemName: "ellipsis.circle")
                    .font(.title3)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("Stage \(index + 1) options")
        }
    }

    @ViewBuilder
    private func stageSection(index: Int) -> some View {
        let stageID = stages[index].id
        Section {
            if isJourneyMode {
                if dynamicTypeSize.isAccessibilitySize {
                    stagePicker(index: index).roomyPicker()
                    stageOptions(index: index)
                } else {
                    HStack {
                        stagePicker(index: index)
                        stageOptions(index: index)
                    }
                }
            }

            PromptField("What were you trying to do?", text: $stages[index].activityAttempted, axis: .vertical)
                .lineLimit(1...3)

            outcomeMenu(index: index)

            if stages[index].outcome == .completedWithHumanSupport {
                Label("Add who helped below, so you're reminded they may not be there next time.", systemImage: "info.circle.fill")
                    .font(.footnote)
                    .foregroundStyle(AccessTheme.uncertain)
            }

            ForEach(stages[index].factors) { factor in
                FactorChipView(
                    kind: factor.kind,
                    label: factor.label,
                    domain: factor.domain,
                    dependability: factor.dependability,
                    detail: factor.detail,
                    onEdit: {
                        hideKeyboard()
                        factorBeingEdited = factor
                    },
                    onRemove: { stages[index].factors.removeAll { $0.id == factor.id } }
                )
            }

            addFactorButton("Add What Was Difficult", kind: .barrier, stageID: stageID)
            addFactorButton("Add What Helped", kind: .facilitator, stageID: stageID)

            DisclosureGroup(isExpanded: Binding(
                get: { expandedStageIDs.contains(stageID) },
                set: { isOpen in
                    withAnimation(reduceMotion ? nil : AccessTheme.motion) {
                        if isOpen {
                            expandedStageIDs.insert(stageID)
                        } else {
                            expandedStageIDs.remove(stageID)
                        }
                    }
                }
            )) {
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
                                    ? (photo.caption.isEmpty ? "Attached photo" : photo.caption)
                                    : photo.accessibilityDescription
                                )
                        }
                        PromptField("Caption (optional)", text: $stages[index].photos[photoIndex].caption)
                        PromptField("Photo description for VoiceOver", text: $stages[index].photos[photoIndex].accessibilityDescription)
                            .font(.footnote)
                        Button(role: .destructive) {
                            stages[index].photos.remove(at: photoIndex)
                        } label: {
                            Text("Remove Photo")
                                .font(.footnote)
                                .frame(minHeight: 44)
                                .contentShape(Rectangle())
                        }
                        // Borderless, or a tap anywhere in this row would remove the photo.
                        .buttonStyle(.borderless)
                    }
                }

                if CameraPicker.isAvailable {
                    Button {
                        if CameraPicker.isAccessBlocked {
                            showingCameraAccessAlert = true
                        } else {
                            cameraRequest = CameraRequest(id: stageID)
                        }
                    } label: {
                        Label("Take Photo", systemImage: "camera")
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    }
                    .disabled(isProcessingPhoto)
                }

                Button {
                    activePhotoStageID = stageID
                    showingPhotoLibrary = true
                } label: {
                    Label(isProcessingPhoto ? "Adding Photo…" : "Choose Photo", systemImage: "photo.on.rectangle")
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                }
                .disabled(isProcessingPhoto)

                PromptField("Notes", text: $stages[index].notes, axis: .vertical)
                    .lineLimit(2...4)

                PromptField("Remember for next time", text: $stages[index].futureConsideration, axis: .vertical)
                    .lineLimit(1...3)

                Picker("Kind of Activity", selection: $stages[index].activityCategory) {
                    ForEach(ActivityCategory.allCases) { category in
                        Label(category.displayName, systemImage: category.symbolName).tag(category)
                    }
                }
                .roomyPicker()
            } label: {
                Text("Photo, Notes & Reminder (Optional)")
                    .font(.subheadline.weight(.semibold))
            }
        } header: {
            Text(isJourneyMode ? "Stage \(index + 1)" : "What Happened")
        }
    }

    private func addPhoto(_ raw: Data?, toStage stageID: UUID) async {
        defer { isProcessingPhoto = false }
        guard let raw,
              let compressed = await ImageProcessingService.compressJPEGData(from: raw),
              let index = stages.firstIndex(where: { $0.id == stageID }) else {
            showingPhotoError = true
            return
        }
        stages[index].photos.append(DraftPhoto(imageData: compressed))
    }

    /// A menu with its own label, because a standard picker cuts long answers short with very large text.
    private func outcomeMenu(index: Int) -> some View {
        let outcome = stages[index].outcome
        let answer = outcome == .notRecorded ? "Choose" : outcome.displayName
        return Menu {
            Picker("How Did It Go?", selection: $stages[index].outcome) {
                ForEach(EncounterOutcome.allCases) { option in
                    Label(option == .notRecorded ? "Not Recorded" : option.displayName, systemImage: option.symbolName)
                        .tag(option)
                }
            }
            .pickerStyle(.inline)
            .labelsHidden()
        } label: {
            VStack(alignment: .leading, spacing: Space.s) {
                Text("How Did It Go?")
                    .foregroundStyle(Color.primary)
                HStack(alignment: .firstTextBaseline, spacing: Space.s) {
                    if outcome != .notRecorded {
                        Image(systemName: outcome.symbolName)
                    }
                    Text(answer)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.footnote.weight(.medium))
                }
                .foregroundStyle(AccessTheme.primary)
            }
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .accessibilityLabel("How Did It Go?")
        .accessibilityValue(outcome == .notRecorded ? "Not answered" : outcome.displayName)
    }

    /// Otherwise the keyboard returns when the list closes and covers what was just added.
    private func hideKeyboard() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }

    /// Same red triangle and green thumbs-up as saved visits, so the two rows can be told apart without reading.
    private func addFactorButton(_ title: String, kind: FactorKind, stageID: UUID) -> some View {
        let tint = kind == .barrier ? AccessTheme.barrier : AccessTheme.facilitator
        return Button {
            hideKeyboard()
            factorRequest = FactorRequest(
                stageID: stageID,
                kind: kind,
                existing: stages.first { $0.id == stageID }?.factors.filter { $0.kind == kind } ?? []
            )
        } label: {
            HStack(spacing: Space.m) {
                Image(systemName: kind.symbolName)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(tint)
                    .padding(Space.s)
                    .frame(minWidth: 36, minHeight: 36)
                    .background(tint.opacity(0.14), in: RoundedRectangle(cornerRadius: Space.s, style: .continuous))
                Text(title)
                    .foregroundStyle(Color.primary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: Space.xs)
                Image(systemName: "plus")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(tint)
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .accessibilityLabel(title)
    }

    /// The next unused stage after the last one, so a visit isn't sent backwards from the entrance to parking.
    static func suggestedStage(after used: [JourneyStage]) -> JourneyStage {
        let sequence: [JourneyStage] = [.parking, .pathway, .entrance, .interior, .activityArea, .restArea, .exit]
        let start = used.last.flatMap(sequence.firstIndex).map { $0 + 1 } ?? 0
        return sequence[start...].first { !used.contains($0) } ?? .activityArea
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
            let fallbackTitle = stages.first(where: \.isDescribed)?.activityAttempted.trimmingCharacters(in: .whitespacesAndNewlines) ?? "Recorded Visit"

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
        let namedDrafts = drafts.filter(\.isDescribed)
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
            for factor in draft.factors {
                if let existing = encounter.factors.first(where: { $0.id == factor.existingID }) {
                    existing.domain = factor.domain
                    existing.label = factor.label
                    existing.supportSource = factor.supportSource
                    existing.dependability = factor.dependability
                    existing.detail = factor.detail
                    continue
                }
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
