import AccessDiaryCore
import SwiftData
import SwiftUI

struct JournalTabView: View {
    @Binding var selectedTab: AppTab

    @Query(sort: \Visit.visitedAt, order: .reverse) private var visits: [Visit]
    @Query(sort: \Place.updatedAt, order: .reverse) private var places: [Place]

    @State private var showingRecordSheet = false
    @State private var showWalkthrough = false

    private var hasSampleData: Bool {
        visits.contains(where: \.isSampleData) || places.contains(where: \.isSampleData)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    heroRecordCard

                    if hasSampleData {
                        SampleDataBanner {
                            selectedTab = .rehabPrivacy
                        }

                        guidedStoryCard
                    }

                    if !places.isEmpty {
                        beforeYouGoStrip
                    }

                    recentVisitsSection
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("AccessDiary")
            .sheet(isPresented: $showingRecordSheet) {
                RecordExperienceSheet()
            }
        }
    }

    private var heroRecordCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Every Experience Matters")
                    .font(.title3.bold())
                Text("Document barriers, what helped, and whether support can be relied on next time—privately on your device.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Button {
                showingRecordSheet = true
            } label: {
                Label("Record Experience", systemImage: "plus.circle.fill")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 50)
            }
            .buttonStyle(.borderedProminent)
        }
        .accessCard()
    }

    private var guidedStoryCard: some View {
        DisclosureGroup(isExpanded: $showWalkthrough) {
            VStack(alignment: .leading, spacing: 10) {
                walkthroughStep(
                    number: "1",
                    title: "Before You Go & Support Uncertainty",
                    detail: "Open Places → City General Outpatient Clinic to see how AccessDiary flags past reliance on a security guard's help."
                )
                walkthroughStep(
                    number: "2",
                    title: "Compare Repeated Visits",
                    detail: "Tap Compare Visits on the clinic page to contrast Visit 1 (steps + human help) with Visit 2 (East Side Ramp) with full context."
                )
                walkthroughStep(
                    number: "3",
                    title: "Journey Replay",
                    detail: "Open Westfield Civic Centre below to step through a connected 6-stage visit from Parking to Exit."
                )
                walkthroughStep(
                    number: "4",
                    title: "Rehab Collaboration Export",
                    detail: "Open Rehab & Privacy to build and export an offline PDF summary for a physiotherapist or occupational therapist."
                )
            }
            .padding(.top, 8)
        } label: {
            Label("3-Minute Guided Walkthrough", systemImage: "play.circle.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AccessTheme.primary)
        }
        .accessCard(background: AccessTheme.primarySoft, border: AccessTheme.primary.opacity(0.25))
    }

    private func walkthroughStep(number: String, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text(number)
                .font(.caption.bold())
                .foregroundStyle(.white)
                .frame(width: 22, height: 22)
                .background(AccessTheme.primary, in: Circle())
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.caption.weight(.bold))
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var beforeYouGoStrip: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Before You Go")
                    .font(.headline)
                Spacer()
                Button("All Places") {
                    selectedTab = .places
                }
                .font(.subheadline.weight(.semibold))
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(places.prefix(5)) { place in
                        let brief = PreparationEngine.makeBrief(for: place)
                        NavigationLink {
                            PlaceDetailView(place: place)
                        } label: {
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    Image(systemName: place.category.symbolName)
                                        .foregroundStyle(AccessTheme.primary)
                                    Spacer()
                                    if !brief.uncertainSupportWarnings.isEmpty {
                                        Image(systemName: "exclamationmark.bubble.fill")
                                            .foregroundStyle(AccessTheme.uncertain)
                                            .accessibilityLabel("Has uncertain support note")
                                    }
                                }
                                Text(place.name)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.primary)
                                    .lineLimit(2)
                                    .multilineTextAlignment(.leading)

                                Text(brief.hasWarnings ? "Check support notes" : "\(place.visits.count) visit(s) logged")
                                    .font(.caption)
                                    .foregroundStyle(brief.hasWarnings ? AccessTheme.uncertain : .secondary)
                            }
                            .frame(width: 190, alignment: .leading)
                            .accessCard()
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 2)
            }
        }
    }

    private var recentVisitsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Recent Experiences")
                .font(.headline)

            if visits.isEmpty {
                ContentUnavailableView(
                    "No Experiences Recorded Yet",
                    systemImage: "book.closed",
                    description: Text("Tap Record Experience above to capture a barrier, facilitator, or journey.")
                )
                .accessCard()
            } else {
                ForEach(visits) { visit in
                    NavigationLink {
                        JourneyReplayView(visit: visit)
                    } label: {
                        VisitRowCard(visit: visit, showPlaceName: true)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}
