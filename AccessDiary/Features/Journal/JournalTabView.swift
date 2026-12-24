import AccessDiaryCore
import SwiftData
import SwiftUI

struct JournalTabView: View {
    @Binding var selectedTab: AppTab

    @Query(sort: \Visit.visitedAt, order: .reverse) private var visits: [Visit]
    @Query(sort: \Place.updatedAt, order: .reverse) private var places: [Place]

    @State private var showingRecordSheet = false
    @State private var showingSettings = false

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
                    .buttonBorderShape(.capsule)
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                }

                if hasSampleData {
                    NavigationLink {
                        QuickTourView()
                    } label: {
                        Label("Take a Quick Tour", systemImage: "questionmark.circle")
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
                            Button("All Places") {
                                selectedTab = .places
                            }
                            .font(.subheadline)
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
            .sheet(isPresented: $showingSettings) {
                SettingsView()
            }
        }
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
