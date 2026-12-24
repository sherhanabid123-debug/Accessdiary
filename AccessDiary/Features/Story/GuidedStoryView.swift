import AccessDiaryCore
import SwiftUI

/// Shows the main idea in a few taps, using the same views as the rest of the app.
struct GuidedStoryView: View {
    /// What to open when the story closes.
    enum Destination {
        case record, share
    }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let onChoose: (Destination) -> Void

    @State private var story: GuidedStory?
    @State private var didFail = false
    @State private var page: StoryPage = .firstVisit
    @AccessibilityFocusState private var isTitleFocused: Bool

    var body: some View {
        NavigationStack {
            Group {
                if let story {
                    pageView(story)
                } else if didFail {
                    ContentUnavailableView(
                        "The Story Couldn’t Open",
                        systemImage: "book.closed",
                        description: Text("Your own records are not affected.")
                    )
                } else {
                    Color.clear
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(.systemGroupedBackground))
            .navigationTitle("\(page.rawValue + 1) of \(StoryPage.allCases.count)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(page.next == nil || didFail ? "Close" : "Skip") { dismiss() }
                }
            }
        }
        .task {
            guard story == nil else { return }
            story = GuidedStory.load()
            didFail = story == nil
        }
    }

    private func pageView(_ story: GuidedStory) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.l) {
                VStack(alignment: .leading, spacing: Space.s) {
                    Text(page.title)
                        .font(.title2.bold())
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityFocused($isTitleFocused)
                    Text(page.text)
                        .font(.subheadline)
                }
                .fixedSize(horizontal: false, vertical: true)

                content(story)
            }
            .padding(Space.l)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        // A new page is a new scroll view, so it always starts at the top.
        .id(page)
        .transition(.opacity)
        .safeAreaInset(edge: .bottom, spacing: 0) { controls }
    }

    @ViewBuilder
    private func content(_ story: GuidedStory) -> some View {
        switch page {
        case .firstVisit:
            recordCard(story.firstVisit, story.firstEntrance)
        case .question:
            adviceCard(story.adviceAfterFirstVisit)
        case .secondVisit:
            recordCard(story.secondVisit, story.secondEntrance)
        case .comparison:
            SampleDataBadge()
            StageComparisonCard(comparison: story.entranceComparison)
        case .answer:
            adviceCard(story.adviceAfterBothVisits)
            Text("This describes past visits. The place may have changed since then.")
                .font(.footnote)
                .foregroundStyle(AccessTheme.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        case .yourTurn:
            otherChoices
        }
    }

    private func recordCard(_ visit: Visit, _ encounter: Encounter) -> some View {
        VStack(alignment: .leading, spacing: Space.l) {
            AccessibilityAdaptiveStack(spacing: Space.s, verticalAlignment: .top) {
                VStack(alignment: .leading, spacing: Space.xs) {
                    Label(encounter.journeyStage.displayName, systemImage: encounter.journeyStage.symbolName)
                        .labelStyle(CompactLabelStyle())
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AccessTheme.primary)
                    Text(encounter.activityAttempted)
                        .font(.headline)
                    Text(visit.visitedAt.formatted(date: .abbreviated, time: .omitted))
                        .font(.footnote)
                        .foregroundStyle(AccessTheme.secondaryText)
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                SampleDataBadge()
            }
            EncounterDetailsView(encounter: encounter)
        }
        .accessCard()
    }

    @ViewBuilder
    private func adviceCard(_ selection: RouteSelection) -> some View {
        if let route = selection.recommended {
            RecommendedRouteView(route: route, reason: selection.reason)
                .accessCard()
        }
    }

    private var otherChoices: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            choice("Make a Summary to Share", detail: "A PDF for a physiotherapist, occupational therapist or carer.", symbol: "square.and.arrow.up") {
                onChoose(.share)
                dismiss()
            }
            choice("Look Around", detail: "Explore the app on your own.", symbol: "book.pages") {
                dismiss()
            }
            Text("Your records stay on this iPhone. Nothing leaves it unless you share it.")
                .font(.footnote)
                .foregroundStyle(AccessTheme.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func choice(_ title: String, detail: String, symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(alignment: .firstTextBaseline, spacing: Space.m) {
                Image(systemName: symbol)
                    .foregroundStyle(AccessTheme.primary)
                    .frame(minWidth: 24)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: Space.xs) {
                    Text(title)
                        .font(.headline)
                        .foregroundStyle(Color.primary)
                    Text(detail)
                        .font(.subheadline)
                        .foregroundStyle(AccessTheme.secondaryText)
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
            }
            .accessCard()
        }
        .buttonStyle(CardButtonStyle())
    }

    private var controls: some View {
        HStack(spacing: Space.m) {
            Button {
                show(page.previous)
            } label: {
                Image(systemName: "chevron.backward")
                    .font(.headline)
                    .frame(minWidth: 32, minHeight: 36)
            }
            .buttonStyle(.bordered)
            .disabled(page.previous == nil)
            .accessibilityLabel("Back")

            Button {
                if let next = page.next {
                    show(next)
                } else {
                    onChoose(.record)
                    dismiss()
                }
            } label: {
                Text(page.next == nil ? "Record a Visit" : "Next")
                    .font(.headline)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .frame(maxWidth: .infinity, minHeight: 36)
            }
            .buttonStyle(.borderedProminent)
            .tint(AccessTheme.primaryFill)
        }
        .buttonBorderShape(.capsule)
        // The bar covers the page, so it stops growing before it hides what is being read.
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .padding(.horizontal, Space.l)
        .padding(.vertical, Space.s)
        .background(Color(.systemGroupedBackground))
    }

    private func show(_ newPage: StoryPage?) {
        guard let newPage else { return }
        withAnimation(reduceMotion ? nil : AccessTheme.motion) {
            page = newPage
        }
        // VoiceOver starts reading at the new page's title.
        Task { isTitleFocused = true }
    }
}
