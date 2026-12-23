import AccessDiaryCore
import SwiftData
import SwiftUI

struct RehabPrivacyTabView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var preferences

    @Query(sort: \Place.name) private var places: [Place]
    @Query(sort: \FunctionalGoal.updatedAt, order: .reverse) private var goals: [FunctionalGoal]

    @State private var excludedPlaceIDs: Set<UUID> = []
    /// `nil` until the user chooses, so the default can follow whether they have their own visits yet.
    @State private var includeSamplesChoice: Bool?
    @State private var includeGoals: Bool = true
    @State private var includePhotos: Bool = true

    @State private var exportedPDFURL: URL?
    @State private var markdownPreviewText: String?
    @State private var isExportingPDF: Bool = false
    @State private var statusBannerMessage: String?
    @State private var showingEraseConfirmation: Bool = false

    private var hasSampleData: Bool {
        places.contains(where: \.isSampleData) || goals.contains(where: \.isSampleData)
    }

    private var hasPersonalVisits: Bool {
        places.contains { $0.visits.contains { !$0.isSampleData } }
    }

    private var includeSamples: Bool {
        includeSamplesChoice ?? !hasPersonalVisits
    }

    private var exportablePlaces: [Place] {
        includeSamples ? places : places.filter(\.hasPersonalContent)
    }

    private var chosenPlaces: [Place] {
        exportablePlaces.filter { !excludedPlaceIDs.contains($0.id) }
    }

    private func exportVisitCount(for place: Place) -> Int {
        place.visits.filter { includeSamples || !$0.isSampleData }.count
    }

    var body: some View {
        @Bindable var prefs = preferences

        NavigationStack {
            Form {
                rehabExportSection
                privacyGuaranteeSection
                preferencesSection(prefs: prefs)
                sampleDataAndStorageSection
            }
            .navigationTitle("Rehab & Privacy")
            // A PDF made from earlier choices or records must not stay shareable after they change.
            .onAppear { exportedPDFURL = nil }
            .onChange(of: excludedPlaceIDs) { _, _ in exportedPDFURL = nil }
            .onChange(of: includeSamples) { _, _ in exportedPDFURL = nil }
            .onChange(of: includeGoals) { _, _ in exportedPDFURL = nil }
            .onChange(of: includePhotos) { _, _ in exportedPDFURL = nil }
            .sheet(item: Binding(
                get: { markdownPreviewText.map { PreviewTextPayload(text: $0) } },
                set: { if $0 == nil { markdownPreviewText = nil } }
            )) { payload in
                SummaryPreviewSheet(text: payload.text)
            }
            .confirmationDialog(
                "Erase All Local AccessDiary Data?",
                isPresented: $showingEraseConfirmation,
                titleVisibility: .visible
            ) {
                Button("Delete All Places, Visits & Goals", role: .destructive) {
                    eraseAllData()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This permanently deletes all records stored on this device. This cannot be undone.")
            }
        }
    }

    @ViewBuilder
    private var rehabExportSection: some View {
        if places.isEmpty {
            Section("Consultation Summary") {
                Text("Add at least one place and visit to generate a rehabilitation summary.")
                    .foregroundStyle(AccessTheme.secondaryText)
            }
        } else {
            Section {
                ForEach(exportablePlaces) { place in
                    Toggle(isOn: Binding(
                        get: { !excludedPlaceIDs.contains(place.id) },
                        set: { included in
                            if included {
                                excludedPlaceIDs.remove(place.id)
                            } else {
                                excludedPlaceIDs.insert(place.id)
                            }
                        }
                    )) {
                        VStack(alignment: .leading, spacing: Space.xxs) {
                            Text(place.name)
                            Text("\(exportVisitCount(for: place)) \(exportVisitCount(for: place) == 1 ? "visit" : "visits")")
                                .font(.footnote)
                                .foregroundStyle(AccessTheme.secondaryText)
                        }
                    }
                }
            } header: {
                Text("Places to Share")
            }

            Section("Also Include") {
                if hasSampleData {
                    Toggle("Sample Records", isOn: Binding(
                        get: { includeSamples },
                        set: { includeSamplesChoice = $0 }
                    ))
                }
                Toggle("Goals", isOn: $includeGoals)
                Toggle("Photos", isOn: $includePhotos)
            }

            Section {
                VStack(spacing: Space.m) {
                    if let exportedPDFURL {
                        ShareLink(item: exportedPDFURL) {
                            exportLabel("Share PDF", symbol: "square.and.arrow.up")
                        }
                        .buttonStyle(.borderedProminent)
                    } else {
                        Button(action: generatePDF) {
                            exportLabel(isExportingPDF ? "Creating PDF…" : "Create PDF Summary", symbol: "doc.richtext")
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(chosenPlaces.isEmpty || isExportingPDF)
                    }

                    Button {
                        markdownPreviewText = ConsultationSummaryFormatter.renderMarkdownText(from: buildCurrentReport())
                    } label: {
                        exportLabel("Preview as Text", symbol: "doc.plaintext")
                    }
                    .buttonStyle(.bordered)
                    .disabled(chosenPlaces.isEmpty)
                }
                .buttonBorderShape(.capsule)
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            } footer: {
                Text("You choose exactly what to share with physiotherapists, occupational therapists, or caregivers. Summaries are made on this iPhone, without a network connection.")
            }
        }
    }

    private func exportLabel(_ title: String, symbol: String) -> some View {
        Label(title, systemImage: symbol)
            .labelStyle(CompactLabelStyle())
            .font(.headline)
            .frame(maxWidth: .infinity, minHeight: 44)
    }

    private var privacyGuaranteeSection: some View {
        Section("Privacy & Offline Design") {
            Label("100% On-Device Storage", systemImage: "lock.shield.fill")
            Text("AccessDiary requires no internet connection, no account, and no cloud database. Photos, notes, and places stay privately on your iPhone unless you explicitly export them.")
                .font(.footnote)
                .foregroundStyle(AccessTheme.secondaryText)
        }
    }

    private func preferencesSection(prefs: AppPreferences) -> some View {
        Section("Capture & Accessibility Preferences") {
            Picker("Default Capture Mode", selection: Binding(
                get: { prefs.defaultCaptureMode },
                set: { prefs.defaultCaptureMode = $0 }
            )) {
                ForEach(DefaultCaptureMode.allCases) { mode in
                    Text(mode.displayName).tag(mode)
                }
            }

            TextField(
                "Default mobility aid note (e.g., KAFOs + cane)",
                text: Binding(
                    get: { prefs.defaultMobilityContext },
                    set: { prefs.defaultMobilityContext = $0 }
                )
            )

            Toggle("Haptic Confirmation on Save", isOn: Binding(
                get: { prefs.hapticsEnabled },
                set: { prefs.hapticsEnabled = $0 }
            ))
        }
    }

    private var sampleDataAndStorageSection: some View {
        Section {
            if let statusBannerMessage {
                Text(statusBannerMessage)
                    .font(.footnote)
                    .foregroundStyle(AccessTheme.primary)
            }

            if hasSampleData {
                Button("Remove Sample Data (Keep My Records)") {
                    do {
                        try SampleDataSeeder.clearSampleData(context: modelContext)
                        statusBannerMessage = "Sample data removed. Your own records remain untouched."
                    } catch {
                        statusBannerMessage = "Could not remove sample data: \(error.localizedDescription)"
                    }
                }
            } else {
                Button("Load Sample Story for Exploration") {
                    do {
                        try SampleDataSeeder.resetSampleData(context: modelContext)
                        statusBannerMessage = "Sample story loaded."
                    } catch {
                        statusBannerMessage = "Could not load sample data: \(error.localizedDescription)"
                    }
                }
            }

            Button("Erase All Local Data", role: .destructive) {
                showingEraseConfirmation = true
            }
        } header: {
            Text("Data Management")
        }
    }

    private func buildCurrentReport() -> ConsultationReport {
        let chosenGoals = includeGoals ? goals : []
        return ConsultationSummaryFormatter.buildReport(
            places: chosenPlaces,
            goals: chosenGoals,
            includePhotos: includePhotos,
            includeSampleData: includeSamples
        )
    }

    private func generatePDF() {
        let report = buildCurrentReport()
        isExportingPDF = true
        Task {
            defer { isExportingPDF = false }
            do {
                let url = try await ConsultationPDFExporter.exportPDF(from: report)
                exportedPDFURL = url
                HapticsService.success(enabled: preferences.hapticsEnabled)
                statusBannerMessage = "PDF ready to share below."
            } catch {
                statusBannerMessage = "PDF generation failed: \(error.localizedDescription)"
            }
        }
    }

    private func eraseAllData() {
        do {
            for goal in goals { modelContext.delete(goal) }
            for place in places { modelContext.delete(place) }
            let remainingVisits = try modelContext.fetch(FetchDescriptor<Visit>())
            for visit in remainingVisits { modelContext.delete(visit) }
            try modelContext.save()
            exportedPDFURL = nil
            statusBannerMessage = "All local data erased."
        } catch {
            statusBannerMessage = "Failed to erase data: \(error.localizedDescription)"
        }
    }
}

private struct PreviewTextPayload: Identifiable {
    let id = UUID()
    let text: String
}

private struct SummaryPreviewSheet: View {
    @Environment(\.dismiss) private var dismiss
    let text: String

    var body: some View {
        NavigationStack {
            ScrollView {
                Text(text)
                    .font(.system(.footnote, design: .monospaced))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
                    .textSelection(.enabled)
            }
            .navigationTitle("Summary Preview")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    ShareLink(item: text) {
                        Label("Share Text", systemImage: "square.and.arrow.up")
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
