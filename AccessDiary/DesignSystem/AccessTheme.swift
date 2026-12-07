import SwiftUI

/// Visual tokens and adaptive layout helpers grounded in WCAG contrast and Apple HIG.
enum AccessTheme {
    // Primary supportive teal (calm, empowering, non-clinical)
    static let primary = Color(red: 0.05, green: 0.44, blue: 0.44)
    static let primarySoft = Color(red: 0.05, green: 0.44, blue: 0.44).opacity(0.12)

    // Semantic factor & dependability colors (always paired with SF Symbols + text)
    static let barrier = Color(red: 0.75, green: 0.22, blue: 0.17)
    static let barrierSoft = Color(red: 0.75, green: 0.22, blue: 0.17).opacity(0.11)

    static let facilitator = Color(red: 0.09, green: 0.48, blue: 0.34)
    static let facilitatorSoft = Color(red: 0.09, green: 0.48, blue: 0.34).opacity(0.11)

    static let uncertain = Color(red: 0.72, green: 0.38, blue: 0.04)
    static let uncertainSoft = Color(red: 0.85, green: 0.49, blue: 0.08).opacity(0.13)

    static let variable = Color(red: 0.24, green: 0.37, blue: 0.62)
    static let variableSoft = Color(red: 0.24, green: 0.37, blue: 0.62).opacity(0.12)

    static let sampleAccent = Color(red: 0.38, green: 0.31, blue: 0.65)
    static let sampleSoft = Color(red: 0.38, green: 0.31, blue: 0.65).opacity(0.12)

    static let cardCornerRadius: CGFloat = 18
    static let minTouchTarget: CGFloat = 48
}

struct AccessCardModifier: ViewModifier {
    var backgroundColor: Color = Color(.secondarySystemGroupedBackground)
    var borderColor: Color = Color(.separator).opacity(0.35)

    func body(content: Content) -> some View {
        content
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(backgroundColor, in: RoundedRectangle(cornerRadius: AccessTheme.cardCornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: AccessTheme.cardCornerRadius, style: .continuous)
                    .strokeBorder(borderColor, lineWidth: 1)
            )
    }
}

extension View {
    func accessCard(
        background: Color = Color(.secondarySystemGroupedBackground),
        border: Color = Color(.separator).opacity(0.35)
    ) -> some View {
        modifier(AccessCardModifier(backgroundColor: background, borderColor: border))
    }
}

/// Switches between HStack and VStack when Dynamic Type reaches accessibility sizes.
struct AccessibilityAdaptiveStack<Content: View>: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    var spacing: CGFloat = 12
    var horizontalAlignment: HorizontalAlignment = .leading
    var verticalAlignment: VerticalAlignment = .center
    @ViewBuilder var content: () -> Content

    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: horizontalAlignment, spacing: spacing) {
                content()
            }
        } else {
            HStack(alignment: verticalAlignment, spacing: spacing) {
                content()
            }
        }
    }
}
