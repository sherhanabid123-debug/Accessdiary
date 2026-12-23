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
    @Namespace private var placeCards

    private var hasSampleData: Bool {
        visits.contains(where: \.isSampleData) || places.contains(where: \.isSampleData)
    }

    private var carouselContentWidth: CGFloat {
        dynamicTypeSize.isAccessibilitySize ? 228 : 180
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.xl) {
                    heroRecordCard
                        .padding(.horizontal, Space.l)

                    if hasSampleData {
                        VStack(alignment: .leading, spacing: Space.xs) {
                            guidedStoryCard
                            SampleDataBanner {
                                selectedTab = .rehabPrivacy
                            }
                        }
                        .padding(.horizontal, Space.l)
                    }

                    if !places.isEmpty {
                        beforeYouGoStrip
                    }

                    recentVisitsSection
                        .padding(.horizontal, Space.l)
                }
                .padding(.top, Space.m)
                .padding(.bottom, Space.s)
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
        VStack(alignment: .leading, spacing: Space.l) {
            VStack(alignment: .leading, spacing: Space.s) {
                Text("Every Experience Matters")
                    .font(.title3.bold())
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)

                Text("Document barriers, what helped, and whether support can be relied on next time—privately on your device.")
                    .font(.subheadline)
                    .foregroundStyle(AccessTheme.secondaryText)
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
                        withAnimation(AccessTheme.motion) {
                            showWalkthrough = newValue
                        }
                    }
                }
            )
        ) {
            VStack(alignment: .leading, spacing: Space.m) {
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
        .padding(.horizontal, Space.l)
        .padding(.vertical, Space.m)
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
        HStack(alignment: .top, spacing: Space.m) {
            Text(number)
                .font(.footnote.bold())
                .foregroundStyle(.white)
                .frame(minWidth: 22, minHeight: 22)
                .background(AccessTheme.primary, in: Circle())
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: Space.xxs) {
                Text(title)
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(.primary)
                Text(detail)
                    .font(.footnote)
                    .foregroundStyle(AccessTheme.secondaryText)
                    .lineSpacing(1.5)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var beforeYouGoStrip: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            HStack(alignment: .firstTextBaseline) {
                Text("Before You Go")
                    .font(.title3.bold())
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Button("All Places") {
                    selectedTab = .places
                }
                .font(.subheadline.weight(.semibold))
                .frame(minHeight: 44)
                .contentShape(Rectangle())
                .accessibilityHint("Switches to the Places tab.")
            }
            .padding(.horizontal, Space.l)

            ScrollView(.horizontal, showsIndicators: false) {
                Grid(horizontalSpacing: 12) {
                    GridRow {
                        ForEach(places.prefix(5)) { place in
                            let brief = PreparationEngine.makeBrief(for: place)
                            NavigationLink {
                                PlaceDetailView(place: place)
                                    .navigationTransition(.zoom(sourceID: place.id, in: placeCards))
                            } label: {
                                BeforeYouGoPlaceCard(
                                    place: place,
                                    brief: brief,
                                    contentWidth: carouselContentWidth,
                                    isAccessibilitySize: dynamicTypeSize.isAccessibilitySize
                                )
                                .matchedTransitionSource(id: place.id, in: placeCards)
                            }
                            .buttonStyle(CardButtonStyle())
                        }
                    }
                }
            }
            .contentMargins(.horizontal, 16, for: .scrollContent)
        }
    }

    private var recentVisitsSection: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            Text("Recent Experiences")
                .font(.title3.bold())
                .accessibilityAddTraits(.isHeader)

            if visits.isEmpty {
                ContentUnavailableView(
                    "No Experiences Recorded Yet",
                    systemImage: "book.closed",
                    description: Text("Tap Record Experience above to capture a barrier, facilitator, or journey.")
                )
                .accessCard()
            } else {
                // Not lazy: a lazy stack left visible cards out of the VoiceOver order.
                VStack(spacing: Space.m) {
                    ForEach(visits) { visit in
                        NavigationLink {
                            JourneyReplayView(visit: visit)
                        } label: {
                            JournalVisitCard(visit: visit)
                        }
                        .buttonStyle(CardButtonStyle())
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
            return ("No visits logged yet", nil, AccessTheme.secondaryText)
        }
        let visitWord = brief.totalVisits == 1 ? "visit" : "visits"
        return ("\(brief.totalVisits) \(visitWord) logged", nil, AccessTheme.secondaryText)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            HStack(alignment: .center, spacing: Space.s) {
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
                .font(.footnote.weight(statusInfo.symbol == nil ? .regular : .medium))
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
        VStack(alignment: .leading, spacing: Space.m) {
            HStack(alignment: .top, spacing: Space.s) {
                VStack(alignment: .leading, spacing: Space.xs) {
                    if let place = visit.place {
                        Label(place.name, systemImage: place.category.symbolName)
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(AccessTheme.primary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    Text(visit.title)
                        .font(.headline)
                        .foregroundStyle(.primary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)

                    Text(visit.visitedAt.formatted(date: .abbreviated, time: .omitted))
                        .font(.footnote)
                        .foregroundStyle(AccessTheme.secondaryText)
                }

                Spacer(minLength: 6)

                HStack(spacing: Space.s) {
                    if visit.isSampleData {
                        SampleDataBadge()
                    }
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(AccessTheme.secondaryText)
                        .accessibilityHidden(true)
                }
                .padding(.top, 2)
            }

            AccessibilityAdaptiveStack(spacing: Space.m, horizontalAlignment: .leading, verticalAlignment: .center) {
                Label(stageSummaryText, systemImage: stageSummarySymbol)
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(AccessTheme.secondaryText)

                if visit.uncertainSupportCount > 0 {
                    Label("\(visit.uncertainSupportCount) uncertain support", systemImage: "exclamationmark.bubble.fill")
                        .font(.footnote.weight(.semibold))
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
