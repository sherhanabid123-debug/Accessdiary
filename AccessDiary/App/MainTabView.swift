import SwiftUI

enum AppTab: Hashable {
    case journal
    case places
    case goalsPatterns
    case rehabPrivacy
}

struct MainTabView: View {
    @State private var selectedTab: AppTab = .journal

    var body: some View {
        TabView(selection: $selectedTab) {
            Tab("Journal", systemImage: "book.pages.fill", value: .journal) {
                JournalTabView(selectedTab: $selectedTab)
            }

            Tab("Places", systemImage: "mappin.and.ellipse", value: .places) {
                PlacesTabView()
            }

            Tab("Goals & Patterns", systemImage: "chart.bar.doc.horizontal.fill", value: .goalsPatterns) {
                GoalsPatternsTabView()
            }

            Tab("Rehab & Privacy", systemImage: "person.text.rectangle.fill", value: .rehabPrivacy) {
                RehabPrivacyTabView()
            }
        }
        .onAppear {
            StartupSignposts.markMainTabViewFirstAppear()
        }
    }
}
