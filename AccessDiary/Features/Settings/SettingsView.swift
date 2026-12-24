import AccessDiaryCore
import SwiftData
import SwiftUI

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(AppPreferences.self) private var preferences

    /// Closes Settings and opens the guided story.
    let onShowStory: () -> Void

    @Query private var places: [Place]
    @Query private var goals: [FunctionalGoal]

    @State private var statusMessage: String?
    @State private var showingEraseConfirmation = false

    private var hasSampleData: Bool {
        places.contains(where: \.isSampleData) || goals.contains(where: \.isSampleData)
    }

    var body: some View {
        @Bindable var preferences = preferences

        NavigationStack {
            Form {
                Section {
                    PromptField("e.g., Cane or wheelchair", text: $preferences.defaultMobilityContext, name: "Equipment I Usually Use")
                } header: {
                    Text("Equipment I Usually Use")
                } footer: {
                    Text("Filled in for you when you record a visit.")
                }

                Section {
                    Button("See How It Works") {
                        onShowStory()
                        dismiss()
                    }
                } footer: {
                    Text("A short story that uses sample visits.")
                }

                Section("Recording") {
                    Picker("Start With", selection: $preferences.defaultCaptureMode) {
                        ForEach(DefaultCaptureMode.allCases) { mode in
                            Text(mode.displayName).tag(mode)
                        }
                    }
                    Toggle("Vibrate When Saved", isOn: $preferences.hapticsEnabled)
                }

                Section {
                    if hasSampleData {
                        Button("Remove Samples") {
                            perform("Samples removed. Your own records are unchanged.") {
                                try SampleDataSeeder.clearSampleData(context: modelContext)
                            }
                        }
                    } else {
                        Button("Add Samples") {
                            perform("Samples added.") {
                                try SampleDataSeeder.resetSampleData(context: modelContext)
                            }
                        }
                    }
                } header: {
                    Text("Samples")
                } footer: {
                    Text("Example visits that show how the app works. Your own records are kept.")
                }

                Section {
                    Button("Erase All Data", role: .destructive) {
                        showingEraseConfirmation = true
                    }
                } footer: {
                    Text("Your records stay on this iPhone. There is no account and no internet connection, and nothing leaves it unless you share it.")
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .alert(statusMessage ?? "", isPresented: .init(
                get: { statusMessage != nil },
                set: { if !$0 { statusMessage = nil } }
            )) {
                Button("OK", role: .cancel) {}
            }
            .confirmationDialog(
                "Erase All Data?",
                isPresented: $showingEraseConfirmation,
                titleVisibility: .visible
            ) {
                Button("Delete All Places, Visits & Goals", role: .destructive) {
                    perform("All data erased.", eraseAllData)
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This permanently deletes all your records, including photos, and the equipment you typed here. This cannot be undone.")
            }
        }
    }

    private func perform(_ successMessage: String, _ action: () throws -> Void) {
        do {
            try action()
            statusMessage = successMessage
        } catch {
            statusMessage = "That didn't work: \(error.localizedDescription)"
        }
    }

    private func eraseAllData() throws {
        // First, so a failure here leaves everything in place and the message is true.
        try ConsultationPDFExporter.deleteSavedPDFs()
        for goal in goals { modelContext.delete(goal) }
        for place in places { modelContext.delete(place) }
        for visit in try modelContext.fetch(FetchDescriptor<Visit>()) { modelContext.delete(visit) }
        try modelContext.save()
        preferences.defaultMobilityContext = ""
    }
}
