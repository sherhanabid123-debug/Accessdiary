import AccessDiaryCore
import OSLog
import SwiftData
import SwiftUI

@MainActor
enum StartupSignposts {
    nonisolated static let logger = Logger(subsystem: "com.accessdiary.app", category: "Startup")
    nonisolated static let signposter = OSSignposter(subsystem: "com.accessdiary.app", category: .pointsOfInterest)

    nonisolated private static let clock = ContinuousClock()
    private static var appInitInstant: ContinuousClock.Instant?
    private static var mainTabWaitState: OSSignpostIntervalState?
    private static var didMarkFirstFrame = false
    private static var didMarkMainTabAppear = false

    static func markAppInit() {
        appInitInstant = clock.now
        signposter.emitEvent("AppInit")
    }

    static func markFirstSwiftUIFrame() {
        guard !didMarkFirstFrame else { return }
        didMarkFirstFrame = true
        signposter.emitEvent("FirstSwiftUIFrame")
        if let start = appInitInstant {
            let elapsed = start.duration(to: clock.now)
            logger.notice("FirstSwiftUIFrame after \(elapsed.formatted(.units(allowed: [.milliseconds], width: .abbreviated)))")
        }
    }

    nonisolated static func beginContainerCreation() -> OSSignpostIntervalState {
        signposter.beginInterval("ContainerCreation")
    }

    nonisolated static func endContainerCreation(_ state: OSSignpostIntervalState, start: ContinuousClock.Instant) {
        signposter.endInterval("ContainerCreation", state)
        let elapsed = start.duration(to: clock.now)
        logger.notice("ContainerCreation took \(elapsed.formatted(.units(allowed: [.milliseconds], width: .abbreviated)))")
    }

    static func beginSampleSeeding() -> OSSignpostIntervalState {
        signposter.beginInterval("SampleSeeding")
    }

    static func endSampleSeeding(_ state: OSSignpostIntervalState, start: ContinuousClock.Instant) {
        signposter.endInterval("SampleSeeding", state)
        let elapsed = start.duration(to: clock.now)
        logger.notice("SampleSeeding took \(elapsed.formatted(.units(allowed: [.milliseconds], width: .abbreviated)))")
    }

    static func beginMainTabViewWait() {
        mainTabWaitState = signposter.beginInterval("MainTabViewFirstAppear")
    }

    static func markMainTabViewFirstAppear() {
        guard !didMarkMainTabAppear else { return }
        didMarkMainTabAppear = true
        if let state = mainTabWaitState {
            signposter.endInterval("MainTabViewFirstAppear", state)
            mainTabWaitState = nil
        }
        signposter.emitEvent("MainTabViewFirstAppear")
        if let start = appInitInstant {
            let elapsed = start.duration(to: clock.now)
            logger.notice("TotalToMainTabViewFirstAppear: \(elapsed.formatted(.units(allowed: [.milliseconds], width: .abbreviated)))")
        }
    }
}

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

    /// Started in `init` so the database opens while iOS is still preparing the first frame.
    private let containerTask: Task<ModelContainer, any Error>

    init() {
        StartupSignposts.markAppInit()
        containerTask = Task.detached(priority: .userInitiated) {
            let start = ContinuousClock().now
            let interval = StartupSignposts.beginContainerCreation()
            let container = try AccessDiarySchema.makeContainer(inMemory: false)
            StartupSignposts.endContainerCreation(interval, start: start)
            return container
        }
    }

    var body: some Scene {
        WindowGroup {
            Group {
                switch storageState {
                case .loading:
                    LaunchLoadingView()
                        .onAppear {
                            StartupSignposts.markFirstSwiftUIFrame()
                        }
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
            let container = try await containerTask.value

            let seedStart = ContinuousClock().now
            let seedInterval = StartupSignposts.beginSampleSeeding()
            try SampleDataSeeder.seedIfEmpty(context: container.mainContext)
            StartupSignposts.endSampleSeeding(seedInterval, start: seedStart)

            StartupSignposts.beginMainTabViewWait()
            storageState = .ready(container)
        } catch {
            storageState = .failed(error.localizedDescription)
        }
    }
}

/// Matches the launch screen in Info.plist, so the change from iOS's screen to the app's isn't visible.
private struct LaunchLoadingView: View {
    @State private var showsProgress = false

    var body: some View {
        ZStack {
            Color("LaunchBackground")
            Image("LaunchTitle")
            if showsProgress {
                ProgressView()
                    .offset(y: 56)
            }
        }
        .ignoresSafeArea()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Opening AccessDiary")
        .task {
            // Only a slow start needs a spinner; on a normal one it would just flash.
            try? await Task.sleep(for: .seconds(1))
            showsProgress = !Task.isCancelled
        }
    }
}
