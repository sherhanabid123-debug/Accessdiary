import AccessDiaryCore
import SwiftUI

/// Shows the journey `RouteEngine` picked, stop by stop, exactly as it was recorded.
struct RecommendedRouteView: View {
    let route: RouteOption
    let reason: String
    let visit: Visit?

    /// The best recorded journey can still have a weak point, and the heading alone would hide it.
    private var caution: String? {
        switch route.weakestSupport {
        case .uncertain: return "Part of this visit relied on help that may not be there. Plan for that stop."
        case .notRecorded: return "Some of what helped on this visit wasn't recorded."
        default: return nil
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Most dependable way so far")
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)

                AccessibilityAdaptiveStack(spacing: 8) {
                    Text("\(route.isSample ? "From the sample visit on" : "From your visit on") \(route.visitedAt.formatted(date: .abbreviated, time: .omitted))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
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
                        .font(.caption)
                        .foregroundStyle(.secondary)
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

            if let visit {
                NavigationLink {
                    JourneyReplayView(visit: visit)
                } label: {
                    Label("Replay This Visit", systemImage: "play.circle.fill")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.bordered)
                .buttonBorderShape(.capsule)
                .tint(AccessTheme.primary)
            }
        }
    }
}

private struct RouteStageRow: View {
    let stage: RouteStage
    let position: Int
    let total: Int

    @ScaledMetric(relativeTo: .subheadline) private var markerSize: CGFloat = 32
    @ScaledMetric(relativeTo: .caption) private var detailIconWidth: CGFloat = 16

    /// Says what is known when no helper was recorded, so a gap is never mistaken for a safe stage.
    private var missingHelperText: String? {
        guard stage.helpers.isEmpty else { return nil }
        switch stage.support {
        case .independent: return "Done independently"
        case .uncertain: return "Someone helped, but who wasn't recorded"
        default: return "What helped wasn't recorded"
        }
    }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: stage.stage.symbolName)
                .font(.caption.weight(.semibold))
                .foregroundStyle(AccessTheme.primary)
                .frame(width: markerSize, height: markerSize)
                .background(AccessTheme.primarySoft, in: Circle())

            VStack(alignment: .leading, spacing: 6) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(stage.stage.displayName)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(stage.activity)
                        .font(.subheadline.weight(.semibold))
                }
                .fixedSize(horizontal: false, vertical: true)

                ForEach(stage.helpers) { helper in
                    VStack(alignment: .leading, spacing: 4) {
                        detail(helper.label, symbol: "hand.thumbsup.fill", color: AccessTheme.facilitator)
                        if helper.dependability != .predictable {
                            CompactDependabilityPill(dependability: helper.dependability)
                                .padding(.leading, detailIconWidth + 6)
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
            .padding(.bottom, position == total ? 0 : 18)
        }
        .background(alignment: .topLeading) {
            if position < total {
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
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Image(systemName: symbol)
                .foregroundStyle(color)
                .frame(width: detailIconWidth)
            Text(text)
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(.caption)
    }

    private var spokenSummary: String {
        var parts = ["Stop \(position) of \(total), \(stage.stage.displayName)", stage.activity]
        parts += stage.helpers.map { "Helped: \($0.label), \($0.dependability.displayName)" }
        if let missingHelperText { parts.append(missingHelperText) }
        parts += stage.barriers.map { "Watch out for: \($0)" }
        return parts.joined(separator: ". ")
    }
}

/// The journeys that weren't picked, with the reason each may be harder to repeat.
struct OtherRoutesView: View {
    let title: String
    let options: [RouteOption]
    let visits: [Visit]

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .accessibilityAddTraits(.isHeader)

            ForEach(options) { option in
                if let visit = visits.first(where: { $0.id == option.id }) {
                    NavigationLink {
                        JourneyReplayView(visit: visit)
                    } label: {
                        row(option)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func row(_ option: RouteOption) -> some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 3) {
                Text(option.title)
                    .font(.subheadline)
                Text("\(option.visitedAt.formatted(date: .abbreviated, time: .omitted)) • \(Self.note(for: option.weakestSupport))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)

            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.tertiary)
                .accessibilityHidden(true)
        }
        .frame(minHeight: 48)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private static func note(for support: RouteSupport) -> String {
        switch support {
        case .independent: return "Done independently"
        case .predictable: return "Used support that is generally predictable"
        case .variable: return "Used support that isn't always available"
        case .notRecorded: return "Some of what helped wasn't recorded"
        case .uncertain: return "Relied on help that may not be there"
        case .blocked: return "One stage couldn't be completed"
        }
    }
}
