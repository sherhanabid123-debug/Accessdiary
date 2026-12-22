import AccessDiaryCore
import SwiftData
import SwiftUI

struct JournalTabView: View {
    @Binding var selectedTab: AppTab

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @Query(sort: \Visit.visitedAt, order: .reverse) private var visits: [Visit]
    @Query(sort: \Place.updatedAt, order: .reverse) private var places: [Place]

    @State private var showingRecordSheet = false
    @State private var showWalkthrough = false

    private var hasSampleData: Bool {
        visits.contains(where: \.isSampleData) || places.contains(where: \.isSampleData)
    }

    private var carouselContentWidth: CGFloat {
        dynamicTypeSize.isAccessibilitySize ? 228 : 180
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    heroRecordCard
                        .padding(.horizontal, 16)

                    if hasSampleData {
                        SampleDataBanner {
                            selectedTab = .rehabPrivacy
                        }
                        .padding(.horizontal, 16)

                        guidedStoryCard
                            .padding(.horizontal, 16)
                    }

                    if !places.isEmpty {
                        beforeYouGoStrip
                    }

                    recentVisitsSection
                        .padding(.horizontal, 16)
                }
                .padding(.top, 12)
                .padding(.bottom, 8)
            }
            .safeAreaPadding(.bottom, 16)
            .modifier(JournalScrollEdgeModifier())
            .background(Color(.systemGroupedBackground))
            .navigationTitle("AccessDiary")
            .sheet(isPresented: $showingRecordSheet) {
                RecordExperienceSheet()
            }
        }
    }

    private var heroRecordCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Every Experience Matters")
                    .font(.title3.bold())
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)

                Text("Document barriers, what helped, and whether support can be relied on next time—privately on your device.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineSpacing(2)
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
            .buttonBorderShape(.capsule)
            .accessibilityHint("Opens a form to record a barrier, facilitator, or multi-stage journey.")
        }
        .accessCard()
    }

    private var guidedStoryCard: some View {
        DisclosureGroup(
            isExpanded: Binding(
                get: { showWalkthrough },
                set: { newValue in
                    if reduceMotion {
                        showWalkthrough = newValue
                    } else {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            showWalkthrough = newValue
                        }
                    }
                }
            )
        ) {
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
            .padding(.top, 10)
        } label: {
            Label("3-Minute Guided Walkthrough", systemImage: "play.circle.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AccessTheme.primary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            AccessTheme.primarySoft,
            in: RoundedRectangle(cornerRadius: AccessTheme.cardCornerRadius, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: AccessTheme.cardCornerRadius, style: .continuous)
                .strokeBorder(AccessTheme.primary.opacity(0.18), lineWidth: 1)
        )
        .accessibilityHint("Expands a 4-step walkthrough of AccessDiary.")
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
                    .foregroundStyle(.primary)
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineSpacing(1.5)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var beforeYouGoStrip: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("Before You Go")
                    .font(.headline)
                Spacer()
                Button("All Places") {
                    selectedTab = .places
                }
                .font(.subheadline.weight(.semibold))
                .frame(minHeight: 36)
                .contentShape(Rectangle())
                .accessibilityHint("Switches to the Places tab.")
            }
            .padding(.horizontal, 16)

            ScrollView(.horizontal, showsIndicators: false) {
                Grid(horizontalSpacing: 12) {
                    GridRow {
                        ForEach(places.prefix(5)) { place in
                            let brief = PreparationEngine.makeBrief(for: place)
                            NavigationLink {
                                PlaceDetailView(place: place)
                            } label: {
                                BeforeYouGoPlaceCard(
                                    place: place,
                                    brief: brief,
                                    contentWidth: carouselContentWidth,
                                    isAccessibilitySize: dynamicTypeSize.isAccessibilitySize
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .contentMargins(.horizontal, 16, for: .scrollContent)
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
                VStack(spacing: 12) {
                    ForEach(visits) { visit in
                        NavigationLink {
                            JourneyReplayView(visit: visit)
                        } label: {
                            JournalVisitCard(visit: visit)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }
}

private struct BeforeYouGoPlaceCard: View {
    let place: Place
    let brief: PreparationBrief
    let contentWidth: CGFloat
    let isAccessibilitySize: Bool

    private var statusInfo: (text: String, symbol: String?, color: Color) {
        if !brief.uncertainSupportWarnings.isEmpty {
            return ("Previous assistance may be unavailable", "exclamationmark.bubble.fill", AccessTheme.uncertain)
        }
        if !brief.variableSupportNotes.isEmpty {
            return ("Feature availability may vary", "clock.badge.questionmark", AccessTheme.variable)
        }
        if brief.totalVisits == 0 {
            return ("No visits logged yet", nil, .secondary)
        }
        let visitWord = brief.totalVisits == 1 ? "visit" : "visits"
        return ("\(brief.totalVisits) \(visitWord) logged", nil, .secondary)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 8) {
                Image(systemName: place.category.symbolName)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AccessTheme.primary)
                    .accessibilityHidden(true)

                Spacer(minLength: 4)

                if let statusSymbol = statusInfo.symbol {
                    Image(systemName: statusSymbol)
                        .font(.subheadline)
                        .foregroundStyle(statusInfo.color)
                        .accessibilityHidden(true)
                }
            }

            Text(place.name)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.primary)
                .lineLimit(isAccessibilitySize ? nil : 2)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 2)

            Text(statusInfo.text)
                .font(.caption.weight(statusInfo.symbol == nil ? .regular : .medium))
                .foregroundStyle(statusInfo.color)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(width: contentWidth, alignment: .leading)
        .frame(maxHeight: .infinity, alignment: .topLeading)
        .accessCard()
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(place.name), \(statusInfo.text)")
        .accessibilityHint("Opens Before You Go preparation details for \(place.name).")
    }
}

private struct JournalVisitCard: View {
    let visit: Visit

    private var stageSummaryText: String {
        visit.isMultiStageJourney ? "\(visit.encounters.count)-Stage Journey" : "Single Moment"
    }

    private var stageSummarySymbol: String {
        visit.isMultiStageJourney
            ? "point.topleft.down.to.point.bottomright.curvepath.fill"
            : "bookmark.fill"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .leading, spacing: 4) {
                    if let place = visit.place {
                        Label(place.name, systemImage: place.category.symbolName)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(AccessTheme.primary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    Text(visit.title)
                        .font(.headline)
                        .foregroundStyle(.primary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)

                    Text(visit.visitedAt.formatted(date: .abbreviated, time: .omitted))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 6)

                HStack(spacing: 6) {
                    if visit.isSampleData {
                        SampleDataBadge()
                    }
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.tertiary)
                        .accessibilityHidden(true)
                }
                .padding(.top, 2)
            }

            AccessibilityAdaptiveStack(spacing: 10, horizontalAlignment: .leading, verticalAlignment: .center) {
                Label(stageSummaryText, systemImage: stageSummarySymbol)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)

                if visit.uncertainSupportCount > 0 {
                    Label("\(visit.uncertainSupportCount) uncertain support", systemImage: "exclamationmark.bubble.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AccessTheme.uncertain)
                }
            }
        }
        .accessCard()
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens \(visit.isMultiStageJourney ? "Journey Replay" : "experience details").")
    }
}

private struct JournalScrollEdgeModifier: ViewModifier {
    func body(content: Content) -> some View {
        #if os(iOS)
        if #available(iOS 26.0, *) {
            content.scrollEdgeEffectStyle(.soft, for: .bottom)
        } else {
            content
        }
        #else
        content
        #endif
    }
}
