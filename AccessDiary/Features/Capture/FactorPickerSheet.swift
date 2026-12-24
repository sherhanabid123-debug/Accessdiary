import AccessDiaryCore
import SwiftUI

struct DraftFactor: Identifiable, Hashable {
    let id = UUID()
    /// Set when this draft came from a saved record, so editing keeps that record.
    var existingID: UUID?
    var kind: FactorKind
    var domain: ICFEnvironmentDomain
    var label: String
    var supportSource: SupportSource?
    var dependability: SupportDependability?
    var detail: String = ""
}

struct FactorPickerSheet: View {
    @Environment(\.dismiss) private var dismiss

    let kind: FactorKind
    @State private var domain: ICFEnvironmentDomain = .physicalAccess
    @State private var label: String = ""
    @State private var supportSource: SupportSource = .fixedFeature
    @State private var dependability: SupportDependability = .predictable
    @State private var detail: String = ""

    let onAdd: (DraftFactor) -> Void

    private var presets: [(String, ICFEnvironmentDomain, SupportSource?)] {
        if kind == .barrier {
            return [
                ("Steps without handrail", .physicalAccess, nil),
                ("Heavy pull/push door", .doorsHardware, nil),
                ("Long walking distance", .distanceEndurance, nil),
                ("Uneven or sloped surface", .physicalAccess, nil),
                ("No seating nearby", .seatingRest, nil),
                ("Crowded or noisy area", .sensoryEnvironment, nil),
                ("Narrow doorway or aisle", .physicalAccess, nil),
                ("Unclear accessible route signage", .wayfinding, nil)
            ]
        } else {
            return [
                ("Sturdy handrail", .physicalAccess, .fixedFeature),
                ("Step-free ramp", .physicalAccess, .fixedFeature),
                ("Automatic sliding door", .doorsHardware, .fixedFeature),
                ("Nearby bench or chair", .seatingRest, .movableFeature),
                ("Staff or security assistance", .humanSupport, .staffAssistance),
                ("Passerby held door / helped", .humanSupport, .passerbyAssistance),
                ("Alternative side entrance", .wayfinding, .personalStrategy),
                ("Smooth level flooring", .physicalAccess, .fixedFeature)
            ]
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Choose One") {
                    ForEach(presets, id: \.0) { preset in
                        Button {
                            label = preset.0
                            domain = preset.1
                            if let source = preset.2 {
                                supportSource = source
                                dependability = source.defaultDependability
                            }
                        } label: {
                            HStack {
                                Label {
                                    Text(preset.0)
                                        .foregroundStyle(Color.primary)
                                } icon: {
                                    Image(systemName: preset.1.symbolName)
                                }
                                Spacer()
                                if label == preset.0 {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(AccessTheme.primary)
                                }
                            }
                            .frame(minHeight: 32)
                            .contentShape(Rectangle())
                        }
                        .accessibilityAddTraits(label == preset.0 ? .isSelected : [])
                    }
                }

                Section("Or Describe It") {
                    TextField(
                        kind == .barrier ? "e.g., 4 steep steps" : "e.g., East side ramp",
                        text: $label
                    )

                    Picker("Kind", selection: $domain) {
                        ForEach(ICFEnvironmentDomain.allCases) { item in
                            Label(item.displayName, systemImage: item.symbolName)
                                .tag(item)
                        }
                    }

                    if kind == .facilitator {
                        Picker("Who or What Helped?", selection: $supportSource) {
                            ForEach(SupportSource.allCases) { source in
                                Text(source.displayName).tag(source)
                            }
                        }
                        .onChange(of: supportSource) { _, newValue in
                            dependability = newValue.defaultDependability
                        }

                        Picker("Will It Be There Next Time?", selection: $dependability) {
                            ForEach(SupportDependability.allCases) { dep in
                                Label(dep.displayName, systemImage: dep.symbolName)
                                    .tag(dep)
                            }
                        }

                        Text(dependability.guidanceNote)
                            .font(.footnote)
                            .foregroundStyle(AccessTheme.secondaryText)
                    }

                    TextField("More about it (optional)", text: $detail, axis: .vertical)
                        .lineLimit(2...4)
                }
            }
            .navigationTitle(kind == .barrier ? "What Was Difficult?" : "What Helped?")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        let trimmed = label.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !trimmed.isEmpty else { return }
                        onAdd(
                            DraftFactor(
                                kind: kind,
                                domain: domain,
                                label: trimmed,
                                supportSource: kind == .facilitator ? supportSource : nil,
                                dependability: kind == .facilitator ? dependability : nil,
                                detail: detail.trimmingCharacters(in: .whitespacesAndNewlines)
                            )
                        )
                        dismiss()
                    }
                    .disabled(label.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}
