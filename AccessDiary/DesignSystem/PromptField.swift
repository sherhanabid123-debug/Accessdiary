import SwiftUI

/// A text field that keeps a spoken name after it is filled in, and shows its whole question at very large text.
/// A plain `TextField` cuts a long prompt short, and VoiceOver loses it once there is text.
struct PromptField: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let prompt: String
    @Binding var text: String
    var axis: Axis = .horizontal
    /// What VoiceOver calls the field, and its heading at very large text once it is filled in. Without it, the prompt is used up to any bracket.
    var name: String?

    init(_ prompt: String, text: Binding<String>, axis: Axis = .horizontal, name: String? = nil) {
        self.prompt = prompt
        self._text = text
        self.axis = axis
        self.name = name
    }

    static func spokenName(for prompt: String) -> String {
        prompt.components(separatedBy: " (").first ?? prompt
    }

    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: Space.xs) {
                Text(text.isEmpty ? prompt : (name ?? prompt))
                    .foregroundStyle(AccessTheme.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityHidden(true)
                field("Type Here")
            }
        } else {
            field(prompt)
        }
    }

    private func field(_ placeholder: String) -> some View {
        TextField(placeholder, text: $text, axis: axis)
            .accessibilityLabel(name ?? Self.spokenName(for: prompt))
    }
}
