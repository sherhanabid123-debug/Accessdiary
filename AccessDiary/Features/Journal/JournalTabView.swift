import AccessDiaryCore
import SwiftData
import SwiftUI

struct JournalTabView: View {
    @Environment(AppPreferences.self) private var preferences
    @Binding var selectedTab: AppTab

    @Query(sort: \Visit.visitedAt, order: .reverse) private var visits: [Visit]
    @Query(sort: \Place.updatedAt, order: .reverse) private var places: [Place]

    @State private var showingRecordSheet = false
    @State private var showingSettings = false
    @State private var showingStory = false
    /// Set in Settings, because the story can only open once Settings has closed.
    @State private var opensStoryNext = false
    @State private var storyChoice: GuidedStoryView.Destination?

    private var hasSampleData: Bool {
        visits.contains(where: \.isSampleData) || places.contains(where: \.isSampleData)
    }

    /// A short list of places there is something to say about; the Places tab has the rest.
    private var placesToPrepareFor: [Place] {
        Array(places.filter { !$0.visits.isEmpty }.prefix(3))
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button {
                        showingRecordSheet = true
                    } label: {
                        Label("Record a Visit", systemImage: "plus")
                            .labelStyle(CompactLabelStyle())
                            .font(.headline)
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(AccessTheme.primaryFill)
                    .buttonBorderShape(.capsule)
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                }

                if hasSampleData {
                    Button {
                        showingStory = true
                    } label: {
                        Label("See How It Works", systemImage: "play.circle")
                            .frame(minHeight: 32)
                    }
                }

                if !placesToPrepareFor.isEmpty {
                    Section {
                        ForEach(placesToPrepareFor) { place in
                            NavigationLink {
                                PlaceDetailView(place: place)
                            } label: {
                                PlaceRow(place: place)
                            }
                        }
                    } header: {
                        HStack(alignment: .firstTextBaseline) {
                            Text("Before You Go")
                            Spacer()
                            Button {
                                selectedTab = .places
                            } label: {
                                Text("All Places")
                                    .font(.subheadline)
                                    .frame(minHeight: 44)
                                    .contentShape(Rectangle())
                            }
                            .accessibilityHint("Switches to the Places tab.")
                        }
                    }
                }

                Section {
                    if visits.isEmpty {
                        ContentUnavailableView(
                            "No Visits Yet",
                            systemImage: "book.closed",
                            description: Text("Record what was difficult and what helped, so you know what to expect next time.")
                        )
                    } else {
                        ForEach(visits) { visit in
                            NavigationLink {
                                JourneyReplayView(visit: visit)
                            } label: {
                                VisitRow(visit: visit)
                            }
                        }
                    }
                } header: {
                    Text("Recent Visits")
                } footer: {
                    if hasSampleData {
                        Text("Entries marked Sample are examples. You can remove them in Settings.")
                    }
                }
            }
            .headerProminence(.increased)
            .navigationTitle("Journal")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingSettings = true
                    } label: {
                        Label("Settings", systemImage: "gearshape")
                    }
                }
            }
            .sheet(isPresented: $showingRecordSheet) {
                RecordExperienceSheet()
            }
            .sheet(isPresented: $showingSettings, onDismiss: {
                if opensStoryNext { showingStory = true }
                opensStoryNext = false
            }) {
                SettingsView { opensStoryNext = true }
            }
            .fullScreenCover(isPresented: $showingStory, onDismiss: finishStory) {
                GuidedStoryView { storyChoice = $0 }
            }
            .onAppear {
                // Only for a new start. Someone with their own visits already knows the app.
                if !preferences.hasSeenStory, !visits.contains(where: { !$0.isSampleData }) {
                    showingStory = true
                }
            }
        }
    }

    private func finishStory() {
        preferences.hasSeenStory = true
        switch storyChoice {
        case .record: showingRecordSheet = true
        case .share: selectedTab = .share
        case nil: break
        }
        storyChoice = nil
    }
}

/// One visit in a list, the same in the Journal and on a place's page.
struct VisitRow: View {
    let visit: Visit
    var showsPlace = true

    private var weakestSupport: RouteSupport? {
        visit.encounters.map(RouteEngine.support).max()
    }

    private var noteColor: Color {
        switch weakestSupport {
        case .blocked: return AccessTheme.barrier
        case .uncertain: return AccessTheme.uncertain
        default: return AccessTheme.secondaryText
        }
    }

    /// In the Journal, only what needs care. On a place's page, always, so its visits can be weighed up.
    private var note: String? {
        guard let weakestSupport else { return nil }
        let needsCare = weakestSupport == .uncertain || weakestSupport == .blocked
        return needsCare || !showsPlace ? weakestSupport.visitNote : nil
    }

    var body: some View {
        AccessibilityAdaptiveStack(spacing: Space.s, verticalAlignment: .top) {
            VStack(alignment: .leading, spacing: Space.xs) {
                Text(visit.title)
                    .font(.headline)
                VStack(alignment: .leading, spacing: Space.xxs) {
                    if showsPlace, let place = visit.place {
                        Text(place.name)
                    }
                    Text(visit.visitedAt.formatted(date: .abbreviated, time: .omitted))
                }
                .font(.footnote)
                .foregroundStyle(AccessTheme.secondaryText)
                if let note {
                    Text(note)
                        .font(.footnote)
                        .foregroundStyle(noteColor)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)

            if visit.isSampleData {
                SampleDataBadge()
            }
        }
        .padding(.vertical, Space.xs)
        .accessibilityElement(children: .combine)
    }
}

extension RouteSupport {
    /// Why a visit may be easy or hard to repeat, judged by its weakest stage.
    var visitNote: String {
        switch self {
        case .independent: return "Done independently"
        case .predictable: return "Used support that is usually there"
        case .variable: return "Used support that isn't always available"
        case .notRecorded: return "Some of what helped wasn't recorded"
        case .uncertain: return "Relied on help that may not be there"
        case .blocked: return "Part of it couldn't be completed"
        }
    }
}
