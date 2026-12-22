import AccessDiaryCore
import OSLog
import SwiftData
import SwiftUI

@MainActor
enum StartupSignposts {
    static let logger = Logger(subsystem: "com.accessdiary.app", category: "Startup")
    static let signposter = OSSignposter(subsystem: "com.accessdiary.app", category: .pointsOfInterest)

    private static let clock = ContinuousClock()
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

    static func beginContainerCreation() -> OSSignpostIntervalState {
        signposter.beginInterval("ContainerCreation")
    }

    static func endContainerCreation(_ state: OSSignpostIntervalState, start: ContinuousClock.Instant) {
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

    init() {
        StartupSignposts.markAppInit()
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
            let clock = ContinuousClock()

            let containerStart = clock.now
            let containerInterval = StartupSignposts.beginContainerCreation()
            let container = try await Task.detached(priority: .userInitiated) {
                try AccessDiarySchema.makeContainer(inMemory: false)
            }.value
            StartupSignposts.endContainerCreation(containerInterval, start: containerStart)

            let seedStart = clock.now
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
