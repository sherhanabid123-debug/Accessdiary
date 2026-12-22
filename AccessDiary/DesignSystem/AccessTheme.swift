import SwiftUI
import UIKit

/// Apple-native adaptive visual tokens grounded in WCAG contrast and system materials.
enum AccessTheme {
    // Primary Apple system accent (adaptive Light/Dark/Increase Contrast)
    static let primary = Color(uiColor: .systemBlue)
    static let primarySoft = Color(uiColor: .systemBlue).opacity(0.08)

    // Semantic factor & dependability colors (adaptive for Light & Dark Mode contrast)
    static let barrier = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 1.00, green: 0.42, blue: 0.38, alpha: 1)
            : UIColor(red: 0.76, green: 0.17, blue: 0.15, alpha: 1)
    })
    static let barrierSoft = barrier.opacity(0.08)

    static let facilitator = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.25, green: 0.80, blue: 0.46, alpha: 1)
            : UIColor(red: 0.10, green: 0.49, blue: 0.27, alpha: 1)
    })
    static let facilitatorSoft = facilitator.opacity(0.09)

    static let uncertain = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 1.00, green: 0.68, blue: 0.24, alpha: 1)
            : UIColor(red: 0.68, green: 0.39, blue: 0.04, alpha: 1)
    })
    static let uncertainSoft = uncertain.opacity(0.10)

    static let variable = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.55, green: 0.67, blue: 0.92, alpha: 1)
            : UIColor(red: 0.27, green: 0.36, blue: 0.56, alpha: 1)
    })
    static let variableSoft = variable.opacity(0.09)

    // Neutral Apple-native styling for sample indicators
    static let sampleAccent = Color(uiColor: .secondaryLabel)
    static let sampleSoft = Color(uiColor: .tertiarySystemFill)
    static let sampleBannerBackground = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.14, green: 0.14, blue: 0.16, alpha: 1)
            : UIColor(red: 0.91, green: 0.92, blue: 0.94, alpha: 1)
    })

    static let cardCornerRadius: CGFloat = 18
    static let minTouchTarget: CGFloat = 48
}

struct AccessCardModifier: ViewModifier {
    var backgroundColor: Color = Color(.secondarySystemGroupedBackground)
    var borderColor: Color = Color(.separator).opacity(0.20)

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
        border: Color = Color(.separator).opacity(0.20)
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
