import AccessDiaryCore
import SwiftData
import SwiftUI

struct ShareTabView: View {
    @Environment(AppPreferences.self) private var preferences

    @Query(sort: \Place.name) private var places: [Place]
    @Query(sort: \FunctionalGoal.updatedAt, order: .reverse) private var goals: [FunctionalGoal]

    @State private var excludedPlaceIDs: Set<UUID> = []
    /// `nil` until the user chooses, so the default can follow whether they have their own visits yet.
    @State private var includeSamplesChoice: Bool?
    @State private var includeGoals: Bool = true
    @State private var includePhotos: Bool = true

    @State private var exportedPDFURL: URL?
    @State private var previewText: String?
    @State private var isExportingPDF: Bool = false
    @State private var exportErrorMessage: String?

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
        NavigationStack {
            Form {
                rehabExportSection
            }
            .navigationTitle("Share")
            // A PDF made from earlier choices or records must not stay shareable after they change.
            .onAppear { exportedPDFURL = nil }
            .onChange(of: excludedPlaceIDs) { _, _ in exportedPDFURL = nil }
            .onChange(of: includeSamples) { _, _ in exportedPDFURL = nil }
            .onChange(of: includeGoals) { _, _ in exportedPDFURL = nil }
            .onChange(of: includePhotos) { _, _ in exportedPDFURL = nil }
            .sheet(item: Binding(
                get: { previewText.map { PreviewTextPayload(text: $0) } },
                set: { if $0 == nil { previewText = nil } }
            )) { payload in
                SummaryPreviewSheet(text: payload.text)
            }
            .alert("Could Not Create PDF", isPresented: .init(
                get: { exportErrorMessage != nil },
                set: { if !$0 { exportErrorMessage = nil } }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(exportErrorMessage ?? "")
            }
        }
    }

    @ViewBuilder
    private var rehabExportSection: some View {
        if places.isEmpty {
            ContentUnavailableView(
                "Nothing to Share Yet",
                systemImage: "square.and.arrow.up",
                description: Text("Record a visit first. Then you can make a summary for a therapist or carer.")
            )
            .listRowBackground(Color.clear)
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
                Text("Make a summary of these places for a therapist or carer.")
                    .font(.subheadline)
                    .foregroundStyle(AccessTheme.secondaryText)
                    .textCase(nil)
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
                        .tint(AccessTheme.primaryFill)
                    } else {
                        Button(action: generatePDF) {
                            exportLabel(isExportingPDF ? "Creating PDF…" : "Create PDF", symbol: "doc.richtext")
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(AccessTheme.primaryFill)
                        .disabled(chosenPlaces.isEmpty || isExportingPDF)
                    }

                    Button {
                        previewText = ConsultationSummaryFormatter.renderPlainText(from: buildCurrentReport())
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
                Text("Made on this iPhone. Nothing leaves it until you choose to share.")
            }
        }
    }

    private func exportLabel(_ title: String, symbol: String) -> some View {
        Label(title, systemImage: symbol)
            .labelStyle(CompactLabelStyle())
            .font(.headline)
            .frame(maxWidth: .infinity, minHeight: 44)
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
                AccessibilityNotification.Announcement("PDF ready to share").post()
            } catch {
                exportErrorMessage = error.localizedDescription
            }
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
                    .font(.subheadline)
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
