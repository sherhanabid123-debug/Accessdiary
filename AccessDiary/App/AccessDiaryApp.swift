import AccessDiaryCore
import SwiftData
import SwiftUI

@main
struct AccessDiaryApp: App {
    @State private var preferences = AppPreferences()
    @State private var storageState: StorageLoadState = .loading
    @State private var didStartLoadingStorage = false

    private enum StorageLoadState {
        case loading
        case ready(ModelContainer)
        case failed(String)
    }

    var body: some Scene {
        WindowGroup {
            Group {
                switch storageState {
                case .loading:
                    LaunchLoadingView()
                case .ready(let container):
                    MainTabView()
                        .environment(preferences)
                        .tint(AccessTheme.primary)
                        .modelContainer(container)
                case .failed(let message):
                    ContentUnavailableView {
                        Label("Unable to Open Local Storage", systemImage: "externaldrive.badge.exclamationmark")
                    } description: {
                        Text("AccessDiary stores all experiences privately on this device, and could not initialize its local database (\(message)).")
                    }
                }
            }
            .task {
                await initializeStorageIfNeeded()
            }
        }
    }

    private func initializeStorageIfNeeded() async {
        guard !didStartLoadingStorage else { return }
        didStartLoadingStorage = true

        do {
            let container = try await Task.detached(priority: .userInitiated) {
                try AccessDiarySchema.makeContainer(inMemory: false)
            }.value
            try SampleDataSeeder.seedIfEmpty(context: container.mainContext)
            storageState = .ready(container)
        } catch {
            storageState = .failed(error.localizedDescription)
        }
    }
}

private struct LaunchLoadingView: View {
    var body: some View {
        VStack(spacing: 12) {
            Text("AccessDiary")
                .font(.title2.bold())
                .foregroundStyle(.primary)
            Text("Every Experience Matters")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            ProgressView()
                .padding(.top, 6)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemGroupedBackground))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Opening AccessDiary")
    }
}
