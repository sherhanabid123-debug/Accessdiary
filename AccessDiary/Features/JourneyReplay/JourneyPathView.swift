import AccessDiaryCore
import SwiftUI

/// One stage on the journey path. Closed, it shows the outcome and any weak point; open, it shows everything recorded.
struct JourneyPathStage: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .subheadline) private var markerSize: CGFloat = 36

    let encounter: Encounter
    let position: Int
    let total: Int
    let isOpen: Bool
    let isReached: Bool
    let onOpen: () -> Void

    private var isLast: Bool { position == total }
    private var isBlocked: Bool { encounter.outcome == .didNotComplete }

    var body: some View {
        Group {
            // Very large text needs the full width, so the marker moves above and the line is dropped.
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: Space.s) {
                    marker
                    content
                    if !isLast { Divider() }
                }
                .padding(.bottom, isLast ? 0 : Space.l)
            } else {
                HStack(alignment: .top, spacing: Space.m) {
                    marker
                    content.padding(.bottom, isLast ? 0 : Space.xl)
                }
                .background(alignment: .topLeading) { connector }
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        if isOpen {
            VStack(alignment: .leading, spacing: Space.l) {
                heading
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Stage \(position) of \(total), \(encounter.journeyStage.displayName). \(encounter.activityAttempted)")
                    .accessibilityAddTraits(.isHeader)
                EncounterDetailsView(encounter: encounter)
                    .transition(.opacity)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            Button(action: onOpen) {
                HStack(alignment: .top, spacing: Space.s) {
                    VStack(alignment: .leading, spacing: Space.s) {
                        heading
                        closedSummary
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: "chevron.down")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(AccessTheme.secondaryText)
                        .padding(.top, Space.xs)
                }
                .frame(minHeight: 44, alignment: .top)
                .contentShape(Rectangle())
            }
            .buttonStyle(CardButtonStyle())
            .accessibilityLabel(closedSpokenText)
            .accessibilityHint("Shows what was recorded at this stage.")
        }
    }

    private var heading: some View {
        VStack(alignment: .leading, spacing: Space.xxs) {
            Text(encounter.journeyStage.displayName)
                .font(.footnote.weight(.medium))
                .foregroundStyle(isOpen ? AccessTheme.primary : AccessTheme.secondaryText)
            Text(encounter.activityAttempted)
                .font(isOpen ? .headline : .subheadline.weight(.semibold))
                .foregroundStyle(.primary)
        }
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder
    private var closedSummary: some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            if let weakPoint {
                summaryLine(weakPoint.text, symbol: weakPoint.symbol, color: weakPoint.color)
            } else {
                summaryLine(encounter.outcome.shortLabel, symbol: encounter.outcome.symbolName, color: AccessTheme.secondaryText)
            }
            if hidesUnrecordedOutcome {
                summaryLine(SupportGap.outcome.message, symbol: "info.circle", color: AccessTheme.secondaryText)
            }
            if !encounter.barriers.isEmpty {
                summaryLine(barrierCount, symbol: FactorKind.barrier.symbolName, color: AccessTheme.barrier)
            }
        }
    }

    private func summaryLine(_ text: String, symbol: String, color: Color) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Space.s) {
            Image(systemName: symbol)
                .frame(minWidth: 20)
            Text(text)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(.footnote)
        .foregroundStyle(color)
    }

    private var barrierCount: String {
        encounter.barriers.count == 1 ? "1 barrier" : "\(encounter.barriers.count) barriers"
    }

    /// Why this stage might be harder to repeat, using the same rules that pick a route.
    private var weakPoint: (text: String, symbol: String, color: Color)? {
        switch RouteEngine.support(for: encounter) {
        case .blocked:
            return (encounter.outcome.displayName, encounter.outcome.symbolName, AccessTheme.barrier)
        case .uncertain:
            return ("Relied on help that may not be there", SupportDependability.uncertain.symbolName, AccessTheme.uncertain)
        case .variable:
            return ("Used support that isn't always available", SupportDependability.variable.symbolName, AccessTheme.variable)
        case .notRecorded:
            return ((RouteEngine.supportGap(for: encounter) ?? .everything).message, "info.circle", AccessTheme.secondaryText)
        case .independent, .predictable:
            return nil
        }
    }

    /// The weak point can be about who helped, which would leave out that the outcome is unknown.
    private var hidesUnrecordedOutcome: Bool {
        encounter.outcome == .notRecorded && RouteEngine.support(for: encounter) != .notRecorded
    }

    private var closedSpokenText: String {
        var parts = ["Stage \(position) of \(total), \(encounter.journeyStage.displayName)", encounter.activityAttempted]
        parts.append(weakPoint?.text ?? encounter.outcome.displayName)
        if hidesUnrecordedOutcome { parts.append(SupportGap.outcome.message) }
        if !encounter.barriers.isEmpty { parts.append(barrierCount) }
        return parts.joined(separator: ". ")
    }

    private var marker: some View {
        Image(systemName: isBlocked ? "xmark" : encounter.journeyStage.symbolName)
            .font(.footnote.weight(.semibold))
            .foregroundStyle(isOpen ? Color.white : (isBlocked ? AccessTheme.barrier : AccessTheme.primary))
            .frame(width: markerSize, height: markerSize)
            .background(
                isOpen
                    ? (isBlocked ? Color(uiColor: .systemRed) : AccessTheme.primaryFill)
                    : (isBlocked ? AccessTheme.barrierSoft : AccessTheme.primarySoft),
                in: Circle()
            )
            .accessibilityHidden(true)
    }

    @ViewBuilder
    private var connector: some View {
        if !isLast {
            Capsule()
                .fill(AccessTheme.primary.opacity(isReached ? 1 : 0.25))
                .frame(width: 2)
                .padding(.top, markerSize + Space.xs)
                .padding(.bottom, Space.xs)
                .padding(.leading, markerSize / 2 - 1)
                .accessibilityHidden(true)
        }
    }
}

/// Everything recorded at one stage or moment, below its title.
struct EncounterDetailsView: View {
    let encounter: Encounter

    private var gapText: String? {
        switch RouteEngine.supportGap(for: encounter) {
        case .person: return SupportGap.person.message
        case .everything: return "Not recorded" // The heading above already says "What Helped".
        case .outcome, nil: return nil // The badge already says the outcome wasn't recorded.
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.l) {
            OutcomeBadge(outcome: encounter.outcome)

            if !encounter.barriers.isEmpty {
                section("What Was Difficult", color: AccessTheme.barrier) {
                    ForEach(encounter.barriers) { factor in
                        FactorChipView(kind: .barrier, label: factor.label, domain: factor.domain, dependability: nil, detail: factor.detail)
                    }
                }
            }

            if !encounter.facilitators.isEmpty || gapText != nil {
                section("What Helped", color: AccessTheme.facilitator) {
                    ForEach(encounter.facilitators) { factor in
                        FactorChipView(
                            kind: .facilitator,
                            label: factor.label,
                            domain: factor.domain,
                            dependability: factor.dependability,
                            detail: factor.detail
                        )
                    }
                    if let gapText {
                        Label(gapText, systemImage: "info.circle")
                            .labelStyle(CompactLabelStyle())
                            .font(.subheadline)
                            .foregroundStyle(AccessTheme.secondaryText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }

            if !encounter.photos.isEmpty {
                section("Photos", color: .primary) {
                    ForEach(encounter.photos) { photo in
                        if let uiImage = UIImage(data: photo.imageData) {
                            Image(uiImage: uiImage)
                                .resizable()
                                .scaledToFit()
                                .clipShape(RoundedRectangle(cornerRadius: AccessTheme.innerCornerRadius, style: .continuous))
                                .frame(maxWidth: .infinity, maxHeight: 220, alignment: .leading)
                                .accessibilityLabel(
                                    photo.accessibilityDescription.isEmpty
                                    ? (photo.caption.isEmpty ? "Environmental photo" : photo.caption)
                                    : photo.accessibilityDescription
                                )
                            if !photo.caption.isEmpty {
                                Text(photo.caption)
                                    .font(.footnote.weight(.medium))
                                    .foregroundStyle(AccessTheme.secondaryText)
                            }
                        }
                    }
                }
            }

            if !encounter.notes.isEmpty {
                section("Notes", color: .primary) {
                    Text(encounter.notes)
                        .font(.subheadline)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            if !encounter.futureConsideration.isEmpty {
                HStack(alignment: .top, spacing: Space.s) {
                    Image(systemName: "lightbulb.fill")
                        .foregroundStyle(AccessTheme.uncertain)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: Space.xxs) {
                        Text("Remember for Next Time")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(AccessTheme.uncertain)
                        Text(encounter.futureConsideration)
                            .font(.subheadline)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(Space.m)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(AccessTheme.uncertainSoft, in: RoundedRectangle(cornerRadius: AccessTheme.innerCornerRadius, style: .continuous))
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func section<Content: View>(_ title: String, color: Color, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: Space.s) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(color)
                .accessibilityAddTraits(.isHeader)
            content()
        }
    }
}

extension SupportGap {
    var message: String {
        switch self {
        case .person: return "Someone helped, but who wasn't recorded"
        case .everything: return "What helped wasn't recorded"
        case .outcome: return "How it went wasn't recorded"
        }
    }
}
