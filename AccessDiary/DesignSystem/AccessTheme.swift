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
    /// Behind white text. In dark mode with Increase Contrast, system blue turns too pale for white to be read.
    static let primaryFill = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark && traits.accessibilityContrast == .high
            ? UIColor(red: 0.00, green: 0.33, blue: 0.76, alpha: 1)
            : .systemBlue
    })
    static let primarySoft = Color(uiColor: .systemBlue).opacity(0.08)

    // Light colours keep small text at 4.5:1 or more, even on their own soft background over grey.
    // Semantic factor & dependability colors (adaptive for Light & Dark Mode contrast)
    static let barrier = adaptive(
        light: (0.73, 0.15, 0.13), dark: (1.00, 0.42, 0.38),
        strongLight: (0.48, 0.04, 0.03), strongDark: (1.00, 0.73, 0.70)
    )
    static let barrierSoft = barrier.opacity(0.08)

    static let facilitator = adaptive(
        light: (0.06, 0.42, 0.22), dark: (0.25, 0.80, 0.46),
        strongLight: (0.02, 0.29, 0.14), strongDark: (0.45, 0.92, 0.62)
    )
    static let facilitatorSoft = facilitator.opacity(0.09)

    static let uncertain = adaptive(
        light: (0.58, 0.31, 0.02), dark: (1.00, 0.68, 0.24),
        strongLight: (0.40, 0.20, 0.00), strongDark: (1.00, 0.80, 0.48)
    )
    static let uncertainSoft = uncertain.opacity(0.10)

    static let variable = adaptive(
        light: (0.27, 0.36, 0.56), dark: (0.55, 0.67, 0.92),
        strongLight: (0.16, 0.23, 0.42), strongDark: (0.74, 0.82, 1.00)
    )
    static let variableSoft = variable.opacity(0.09)

    /// Supporting text. Darker than the system secondary label so small text stays readable.
    static let secondaryText = adaptive(
        light: (0.36, 0.36, 0.39), dark: (0.70, 0.70, 0.73),
        strongLight: (0.22, 0.22, 0.25), strongDark: (0.86, 0.86, 0.88)
    )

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
    typealias RGB = (red: CGFloat, green: CGFloat, blue: CGFloat)

    /// The strong colours are used when Increase Contrast is on. They keep small text at 7:1 or more.
    private static func adaptive(light: RGB, dark: RGB, strongLight: RGB, strongDark: RGB) -> Color {
        Color(uiColor: UIColor { traits in
            let isStrong = traits.accessibilityContrast == .high
            let rgb = traits.userInterfaceStyle == .dark
                ? (isStrong ? strongDark : dark)
                : (isStrong ? strongLight : light)
            return UIColor(red: rgb.red, green: rgb.green, blue: rgb.blue, alpha: 1)
        })
    }

    /// Badges look like capsules on one line, and keep their text inside the shape when it wraps.
    static let badgeShape = RoundedRectangle(cornerRadius: 16, style: .continuous)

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

private struct BadgeWrapping: ViewModifier {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    func body(content: Content) -> some View {
        if dynamicTypeSize.isAccessibilitySize {
            content.fixedSize(horizontal: false, vertical: true)
        } else {
            content.lineLimit(1).fixedSize()
        }
    }
}

private struct RoomyPicker: ViewModifier {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    func body(content: Content) -> some View {
        if dynamicTypeSize.isAccessibilitySize {
            content.pickerStyle(.navigationLink)
        } else {
            content
        }
    }
}

extension View {
    /// Keeps a badge on one line, except at very large text, where it would push the page off the screen.
    func badgeWrapping() -> some View { modifier(BadgeWrapping()) }

    /// A menu cuts its answer short at very large text, so there the choices open as a page.
    func roomyPicker() -> some View { modifier(RoomyPicker()) }
}
