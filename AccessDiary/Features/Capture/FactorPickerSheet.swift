import AccessDiaryCore
import SwiftUI

struct DraftFactor: Identifiable, Hashable {
    var id = UUID()
    /// Set when this draft came from a saved record, so editing keeps that record.
    var existingID: UUID?
    var kind: FactorKind
    var domain: ICFEnvironmentDomain
    var label: String
    var supportSource: SupportSource?
    var dependability: SupportDependability?
    var detail: String = ""

    fileprivate func matches(_ other: String) -> Bool {
        label.trimmed.caseInsensitiveCompare(other.trimmed) == .orderedSame
    }
}

private extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}

/// The items ticked in the list. It starts with what the stage already has, so nothing can be added twice.
struct FactorSelection {
    let kind: FactorKind
    let initial: [DraftFactor]
    private(set) var items: [DraftFactor]

    init(kind: FactorKind, existing: [DraftFactor]) {
        self.kind = kind
        initial = existing
        items = existing
    }

    static func choices(for kind: FactorKind) -> [DraftFactor] {
        func difficult(_ label: String, _ domain: ICFEnvironmentDomain) -> DraftFactor {
            DraftFactor(kind: .barrier, domain: domain, label: label)
        }
        func helped(_ label: String, _ domain: ICFEnvironmentDomain, _ source: SupportSource) -> DraftFactor {
            DraftFactor(kind: .facilitator, domain: domain, label: label, supportSource: source, dependability: source.defaultDependability)
        }
        if kind == .barrier {
            return [
                difficult("Steps without handrail", .physicalAccess),
                difficult("Heavy pull/push door", .doorsHardware),
                difficult("Long walking distance", .distanceEndurance),
                difficult("Uneven or sloped surface", .physicalAccess),
                difficult("No seating nearby", .seatingRest),
                difficult("Crowded or noisy area", .sensoryEnvironment),
                difficult("Narrow doorway or aisle", .physicalAccess),
                difficult("Unclear accessible route signage", .wayfinding)
            ]
        }
        return [
            helped("Sturdy handrail", .physicalAccess, .fixedFeature),
            helped("Step-free ramp", .physicalAccess, .fixedFeature),
            helped("Automatic sliding door", .doorsHardware, .fixedFeature),
            helped("Nearby bench or chair", .seatingRest, .movableFeature),
            helped("Staff or security assistance", .humanSupport, .staffAssistance),
            helped("Passerby held door / helped", .humanSupport, .passerbyAssistance),
            helped("Alternative side entrance", .wayfinding, .personalStrategy),
            helped("Smooth level flooring", .physicalAccess, .fixedFeature)
        ]
    }

    func item(_ label: String) -> DraftFactor? {
        items.first { $0.matches(label) }
    }

    /// Ticking an item again brings back the version it started with, including its note.
    mutating func toggle(_ choice: DraftFactor) {
        if item(choice.label) != nil {
            items.removeAll { $0.matches(choice.label) }
        } else {
            let original = initial.filter { $0.matches(choice.label) }
            var new = choice
            new.id = UUID()
            items += original.isEmpty ? [new] : original
        }
    }

    mutating func setDependability(_ dependability: SupportDependability, for label: String) {
        guard let index = items.firstIndex(where: { $0.matches(label) }) else { return }
        items[index].dependability = dependability
    }

    /// Everything ticked, plus the described item if it isn't there already.
    func result(adding described: DraftFactor) -> [DraftFactor] {
        guard !described.label.trimmed.isEmpty, item(described.label) == nil else { return items }
        return items + [described.cleaned]
    }

    func addedCount(adding described: DraftFactor) -> Int {
        let initialIDs = Set(initial.map(\.id))
        return result(adding: described).filter { !initialIDs.contains($0.id) }.count
    }
}

private extension DraftFactor {
    var cleaned: DraftFactor {
        var copy = self
        copy.label = label.trimmed
        copy.detail = detail.trimmed
        return copy
    }
}

/// Tick everything that applies, then add it all at once.
struct FactorPickerSheet: View {
    @Environment(\.dismiss) private var dismiss

    private let kind: FactorKind
    /// The common choices, then anything else this stage already has.
    private let choices: [DraftFactor]
    private let onDone: ([DraftFactor]) -> Void
    @State private var selection: FactorSelection
    @State private var described: DraftFactor

    init(kind: FactorKind, existing: [DraftFactor], onDone: @escaping ([DraftFactor]) -> Void) {
        self.kind = kind
        self.onDone = onDone
        let common = FactorSelection.choices(for: kind)
        choices = common + existing.filter { item in !common.contains { $0.matches(item.label) } }
        _selection = State(initialValue: FactorSelection(kind: kind, existing: existing))
        _described = State(initialValue: DraftFactor(
            kind: kind,
            domain: .physicalAccess,
            label: "",
            supportSource: kind == .facilitator ? .fixedFeature : nil,
            dependability: kind == .facilitator ? .predictable : nil
        ))
    }

    private var hasChanges: Bool {
        selection.result(adding: described) != selection.initial
    }

    private var doneTitle: String {
        let count = selection.addedCount(adding: described)
        return count == 0 ? "Done" : "Add \(count)"
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Choose All That Apply") {
                    ForEach(choices) { choice in
                        choiceRow(choice)
                        if kind == .facilitator, let chosen = selection.item(choice.label) {
                            dependabilityMenu(for: chosen)
                        }
                    }
                }

                Section("Or Describe It") {
                    FactorFields(factor: $described)
                }
            }
            .navigationTitle(kind == .barrier ? "What Was Difficult?" : "What Helped?")
            .navigationBarTitleDisplayMode(.inline)
            // Several ticks are easy to lose with an accidental swipe.
            .interactiveDismissDisabled(hasChanges)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(doneTitle) {
                        onDone(selection.result(adding: described))
                        dismiss()
                    }
                    .disabled(!hasChanges)
                }
            }
        }
    }

    private func choiceRow(_ choice: DraftFactor) -> some View {
        let isChosen = selection.item(choice.label) != nil
        return Button {
            selection.toggle(choice)
        } label: {
            HStack {
                Label {
                    Text(choice.label)
                        .foregroundStyle(Color.primary)
                        .fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: choice.domain.symbolName)
                }
                Spacer()
                Image(systemName: isChosen ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(isChosen ? AccessTheme.primary : AccessTheme.secondaryText)
                    .accessibilityHidden(true)
            }
            .frame(minHeight: 32)
            .contentShape(Rectangle())
        }
        .accessibilityLabel(choice.label)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }

    private func dependabilityMenu(for factor: DraftFactor) -> some View {
        // An older record may have no answer. Say so rather than assuming it will be there.
        let answer = factor.dependability?.displayName ?? "Not Recorded"
        return Menu {
            Picker("Will It Be There Next Time?", selection: Binding(
                get: { factor.dependability },
                set: { if let new = $0 { selection.setDependability(new, for: factor.label) } }
            )) {
                ForEach(SupportDependability.allCases) { option in
                    Label(option.displayName, systemImage: option.symbolName).tag(Optional(option))
                }
            }
            .pickerStyle(.inline)
        } label: {
            VStack(alignment: .leading, spacing: Space.xs) {
                Text("Will it be there next time?")
                    .foregroundStyle(AccessTheme.secondaryText)
                HStack(alignment: .firstTextBaseline, spacing: Space.s) {
                    Text(answer)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.footnote.weight(.medium))
                }
                .foregroundStyle(AccessTheme.primary)
            }
            .font(.subheadline)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .accessibilityLabel("\(factor.label). Will it be there next time?")
        .accessibilityValue(answer)
    }
}

/// Corrects one item that was already added.
struct FactorEditSheet: View {
    @Environment(\.dismiss) private var dismiss
    private let original: DraftFactor
    private let onSave: (DraftFactor) -> Void
    @State private var factor: DraftFactor

    init(factor: DraftFactor, onSave: @escaping (DraftFactor) -> Void) {
        original = factor
        self.onSave = onSave
        _factor = State(initialValue: factor)
    }

    var body: some View {
        NavigationStack {
            Form {
                FactorFields(factor: $factor)
            }
            .navigationTitle(factor.kind == .barrier ? "What Was Difficult" : "What Helped")
            .navigationBarTitleDisplayMode(.inline)
            .interactiveDismissDisabled(factor != original)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        onSave(factor.cleaned)
                        dismiss()
                    }
                    .disabled(factor.label.trimmed.isEmpty)
                }
            }
        }
    }
}

private extension View {
    /// A menu cuts its answer short at very large text, so there the choices open as a page.
    @ViewBuilder
    func roomyPicker(_ isLarge: Bool) -> some View {
        if isLarge {
            pickerStyle(.navigationLink)
        } else {
            self
        }
    }
}

private struct FactorFields: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Binding var factor: DraftFactor

    var body: some View {
        PromptField(
            factor.kind == .barrier ? "e.g., 4 steep steps" : "e.g., East side ramp",
            text: $factor.label,
            axis: .vertical,
            name: factor.kind == .barrier ? "What was difficult" : "What helped"
        )

        Picker("Kind", selection: $factor.domain) {
            ForEach(ICFEnvironmentDomain.allCases) { item in
                Label(item.displayName, systemImage: item.symbolName).tag(item)
            }
        }
        .roomyPicker(dynamicTypeSize.isAccessibilitySize)

        if factor.kind == .facilitator {
            // Set together, so the usual answer follows only when the person changes who or what helped.
            Picker("Who or What Helped?", selection: Binding(
                get: { factor.supportSource },
                set: {
                    factor.supportSource = $0
                    if let source = $0 { factor.dependability = source.defaultDependability }
                }
            )) {
                if factor.supportSource == nil {
                    Text("Not Recorded").tag(SupportSource?.none)
                }
                ForEach(SupportSource.allCases) { source in
                    Text(source.displayName).tag(Optional(source))
                }
            }
            .roomyPicker(dynamicTypeSize.isAccessibilitySize)

            Picker("Will It Be There Next Time?", selection: $factor.dependability) {
                if factor.dependability == nil {
                    Text("Not Recorded").tag(SupportDependability?.none)
                }
                ForEach(SupportDependability.allCases) { option in
                    Label(option.displayName, systemImage: option.symbolName).tag(Optional(option))
                }
            }
            .roomyPicker(dynamicTypeSize.isAccessibilitySize)

            if let dependability = factor.dependability {
                Text(dependability.guidanceNote)
                    .font(.footnote)
                    .foregroundStyle(AccessTheme.secondaryText)
            }
        }

        PromptField("More about it (optional)", text: $factor.detail, axis: .vertical)
            .lineLimit(2...4)
    }
}
