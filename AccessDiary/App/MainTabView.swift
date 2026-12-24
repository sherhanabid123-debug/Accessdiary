import SwiftUI

enum AppTab: Hashable {
    case journal
    case places
    case goals
    case share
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

            Tab("Goals", systemImage: "target", value: .goals) {
                GoalsPatternsTabView()
            }

            Tab("Share", systemImage: "square.and.arrow.up", value: .share) {
                ShareTabView()
            }
        }
        .onAppear {
            StartupSignposts.markMainTabViewFirstAppear()
        }
    }
}
