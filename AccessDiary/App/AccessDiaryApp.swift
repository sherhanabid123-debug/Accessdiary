import AccessDiaryCore
import SwiftData
import SwiftUI

@main
struct AccessDiaryApp: App {
    @State private var preferences = AppPreferences()
    private let containerResult: Result<ModelContainer, Error>

    init() {
        do {
            let container = try AccessDiarySchema.makeContainer(inMemory: false)
            try SampleDataSeeder.seedIfEmpty(context: container.mainContext)
            self.containerResult = .success(container)
        } catch {
            self.containerResult = .failure(error)
        }
    }

    var body: some Scene {
        WindowGroup {
            switch containerResult {
            case .success(let container):
                MainTabView()
                    .environment(preferences)
                    .tint(AccessTheme.primary)
                    .modelContainer(container)

            case .failure(let error):
                ContentUnavailableView {
                    Label("Unable to Open Local Storage", systemImage: "externaldrive.badge.exclamationmark")
                } description: {
                    Text("AccessDiary stores all experiences privately on this device, and could not initialize its local database (\(error.localizedDescription)).")
                }
            }
        }
    }
}
