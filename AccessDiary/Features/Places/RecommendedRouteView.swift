import AccessDiaryCore
import SwiftUI

/// Shows the journey `RouteEngine` picked, stop by stop, exactly as it was recorded.
struct RecommendedRouteView: View {
    let route: RouteOption
    let reason: String

    /// The best recorded journey can still have a weak point, and the heading alone would hide it.
    private var caution: String? {
        switch route.weakestSupport {
        case .uncertain: return "Part of this visit relied on help that may not be there. Plan for that stop."
        case .notRecorded:
            return route.hasUnrecordedOutcome
                ? "How part of this visit went wasn't recorded, so it may not have worked."
                : "Some of what helped on this visit wasn't recorded."
        default: return nil
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.l) {
            VStack(alignment: .leading, spacing: Space.s) {
                // "Most dependable" would claim too much when the record doesn't say how it went.
                Text(route.hasUnrecordedOutcome ? "Recorded way so far" : "Most dependable way so far")
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)

                AccessibilityAdaptiveStack(spacing: Space.s) {
                    Text("\(route.isSample ? "From the sample visit on" : "From your visit on") \(route.visitedAt.formatted(date: .abbreviated, time: .omitted))")
                        .font(.footnote)
                        .foregroundStyle(AccessTheme.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                    if route.isSample {
                        SampleDataBadge()
                            .fixedSize()
                    }
                }

                Text(reason)
                    .font(.subheadline)
                    .fixedSize(horizontal: false, vertical: true)

                if let caution {
                    Label(caution, systemImage: "exclamationmark.bubble.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AccessTheme.uncertain)
                        .fixedSize(horizontal: false, vertical: true)
                }

                if !route.mobilityAidSummary.isEmpty {
                    Text("Recorded with: \(route.mobilityAidSummary)")
                        .font(.footnote)
                        .foregroundStyle(AccessTheme.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(route.stages.enumerated()), id: \.element.id) { index, stage in
                    RouteStageRow(
                        stage: stage,
                        position: index + 1,
                        total: route.stages.count
                    )
                }
            }
        }
    }
}

private struct RouteStageRow: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let stage: RouteStage
    let position: Int
    let total: Int

    @ScaledMetric(relativeTo: .subheadline) private var markerSize: CGFloat = 32
    @ScaledMetric(relativeTo: .footnote) private var detailIconWidth: CGFloat = 16

    /// Says what the record leaves out, so a gap is never mistaken for a safe stage.
    private var missingHelperText: String? {
        stage.gap?.message ?? (stage.support == .independent ? "Done independently" : nil)
    }

    /// Very large text needs the full width, so the marker moves above and the line is dropped.
    private var isStacked: Bool { dynamicTypeSize.isAccessibilitySize }

    var body: some View {
        AccessibilityAdaptiveStack(spacing: isStacked ? Space.s : Space.m, verticalAlignment: .top) {
            Image(systemName: stage.stage.symbolName)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(AccessTheme.primary)
                .frame(width: markerSize, height: markerSize)
                .background(AccessTheme.primarySoft, in: Circle())

            VStack(alignment: .leading, spacing: Space.s) {
                VStack(alignment: .leading, spacing: Space.xxs) {
                    Text(stage.stage.displayName)
                        .font(.footnote)
                        .foregroundStyle(AccessTheme.secondaryText)
                    Text(stage.activity)
                        .font(.subheadline.weight(.semibold))
                }
                .fixedSize(horizontal: false, vertical: true)

                ForEach(stage.helpers) { helper in
                    VStack(alignment: .leading, spacing: Space.xs) {
                        detail(helper.label, symbol: "hand.thumbsup.fill", color: AccessTheme.facilitator)
                        if helper.dependability != .predictable {
                            CompactDependabilityPill(dependability: helper.dependability)
                                .padding(.leading, isStacked ? 0 : detailIconWidth + 6)
                        }
                    }
                }

                if let missingHelperText {
                    detail(missingHelperText, symbol: "info.circle", color: .secondary)
                }

                ForEach(Array(stage.barriers.enumerated()), id: \.offset) { _, barrier in
                    detail(barrier, symbol: "exclamationmark.triangle.fill", color: AccessTheme.barrier)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.bottom, position == total ? 0 : Space.l)
        }
        .background(alignment: .topLeading) {
            if position < total && !isStacked {
                Rectangle()
                    .fill(AccessTheme.primary.opacity(0.25))
                    .frame(width: 2)
                    .padding(.top, markerSize)
                    .padding(.leading, markerSize / 2 - 1)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spokenSummary)
    }

    private func detail(_ text: String, symbol: String, color: Color) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Space.s) {
            Image(systemName: symbol)
                .foregroundStyle(color)
                .frame(width: detailIconWidth)
            Text(text)
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(.footnote)
    }

    private var spokenSummary: String {
        var parts = ["Stop \(position) of \(total), \(stage.stage.displayName)", stage.activity]
        parts += stage.helpers.map { "Helped: \($0.label), \($0.dependability.displayName)" }
        if let missingHelperText { parts.append(missingHelperText) }
        parts += stage.barriers.map { "Watch out for: \($0)" }
        return parts.joined(separator: ". ")
    }
}
