import SwiftUI
import UIKit

/// The only gaps used between and inside elements.
enum Space {
    /// A title and its own subtitle
    static let xxs: CGFloat = 2
    /// Closely related lines
    static let xs: CGFloat = 4
    /// An icon and its text, or small controls in a row
    static let s: CGFloat = 8
    /// Groups inside a card, or cards in a list
    static let m: CGFloat = 12
    /// Card padding and screen margins
    static let l: CGFloat = 16
    /// Separate sections of a screen
    static let xl: CGFloat = 24
}

/// Apple-native adaptive visual tokens grounded in WCAG contrast and system materials.
enum AccessTheme {
    // Primary Apple system accent (adaptive Light/Dark/Increase Contrast)
    static let primary = Color(uiColor: .systemBlue)
    static let primarySoft = Color(uiColor: .systemBlue).opacity(0.08)

    // Light colours keep small text at 4.5:1 or more, even on their own soft background over grey.
    // Semantic factor & dependability colors (adaptive for Light & Dark Mode contrast)
    static let barrier = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 1.00, green: 0.42, blue: 0.38, alpha: 1)
            : UIColor(red: 0.73, green: 0.15, blue: 0.13, alpha: 1)
    })
    static let barrierSoft = barrier.opacity(0.08)

    static let facilitator = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.25, green: 0.80, blue: 0.46, alpha: 1)
            : UIColor(red: 0.06, green: 0.42, blue: 0.22, alpha: 1)
    })
    static let facilitatorSoft = facilitator.opacity(0.09)

    static let uncertain = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 1.00, green: 0.68, blue: 0.24, alpha: 1)
            : UIColor(red: 0.58, green: 0.31, blue: 0.02, alpha: 1)
    })
    static let uncertainSoft = uncertain.opacity(0.10)

    static let variable = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.55, green: 0.67, blue: 0.92, alpha: 1)
            : UIColor(red: 0.27, green: 0.36, blue: 0.56, alpha: 1)
    })
    static let variableSoft = variable.opacity(0.09)

    /// Supporting text. Darker than the system secondary label so small text stays readable.
    static let secondaryText = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.70, green: 0.70, blue: 0.73, alpha: 1)
            : UIColor(red: 0.36, green: 0.36, blue: 0.39, alpha: 1)
    })

    // Neutral Apple-native styling for sample indicators
    static let sampleAccent = secondaryText
    static let sampleSoft = Color(uiColor: .tertiarySystemFill)
    static let sampleBannerBackground = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.14, green: 0.14, blue: 0.16, alpha: 1)
            : UIColor(red: 0.91, green: 0.92, blue: 0.94, alpha: 1)
    })

    static let cardCornerRadius: CGFloat = 24
    static let innerCornerRadius: CGFloat = 12
    static let minTouchTarget: CGFloat = 48
}

extension AccessTheme {
    /// The one animation used for state changes. Call sites skip it when Reduce Motion is on.
    static let motion = Animation.snappy(duration: 0.3)
}

/// Gives tappable cards a small press response, so a touch is acknowledged before the next screen opens.
struct CardButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.75 : 1)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.98 : 1)
            .animation(reduceMotion ? nil : AccessTheme.motion, value: configuration.isPressed)
    }
}

struct AccessCardModifier: ViewModifier {
    var backgroundColor: Color = Color(.secondarySystemGroupedBackground)
    var borderColor: Color = Color(.separator).opacity(0.20)

    func body(content: Content) -> some View {
        content
            .padding(Space.l)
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

/// Keeps an icon next to its title inside forms and lists, which otherwise add a wide gap and recolour the icon.
struct CompactLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: Space.s) {
            configuration.icon
            configuration.title
        }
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
