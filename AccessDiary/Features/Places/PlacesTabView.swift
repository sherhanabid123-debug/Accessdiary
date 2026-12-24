import AccessDiaryCore
import SwiftData
import SwiftUI

struct PlacesTabView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query(sort: \Place.updatedAt, order: .reverse) private var places: [Place]

    @State private var searchText: String = ""
    @State private var selectedCategory: PlaceCategory?
    @State private var showingAddPlace = false

    private var filteredPlaces: [Place] {
        places.filter { place in
            let matchesSearch = searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                || place.name.localizedCaseInsensitiveContains(searchText)
                || place.notes.localizedCaseInsensitiveContains(searchText)
            let matchesCategory = selectedCategory == nil || place.category == selectedCategory
            return matchesSearch && matchesCategory
        }
    }

    private var activeCategories: [PlaceCategory] {
        PlaceCategory.allCases.filter { category in
            places.contains(where: { $0.category == category })
        }
    }

    var body: some View {
        NavigationStack {
            List {
                if places.isEmpty {
                    ContentUnavailableView {
                        Label("No Places Yet", systemImage: "mappin.slash")
                    } description: {
                        Text("Add a place you visit, and this page will help you prepare for it.")
                    } actions: {
                        Button("Add Place") {
                            showingAddPlace = true
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(AccessTheme.primaryFill)
                        .buttonBorderShape(.capsule)
                    }
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                } else {
                    if filteredPlaces.isEmpty {
                        ContentUnavailableView {
                            Label("No Matching Places", systemImage: "line.3.horizontal.decrease.circle")
                        } description: {
                            Text("Try a different search or kind of place.")
                        } actions: {
                            if selectedCategory != nil {
                                Button("Show All Places") {
                                    selectCategory(nil)
                                }
                                .buttonStyle(.bordered)
                                .buttonBorderShape(.capsule)
                            }
                        }
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                    } else {
                        Section {
                            ForEach(filteredPlaces) { place in
                                NavigationLink {
                                    PlaceDetailView(place: place)
                                } label: {
                                    PlaceRow(place: place)
                                }
                            }
                        } header: {
                            if let selectedCategory {
                                Text(selectedCategory.displayName)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Places")
            .searchable(text: $searchText, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search")
            .toolbar {
                // With one kind of place there is nothing to filter.
                if activeCategories.count > 1 || selectedCategory != nil {
                    ToolbarItem(placement: .topBarTrailing) {
                        filterMenu
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingAddPlace = true
                    } label: {
                        Label("Add Place", systemImage: "plus")
                    }
                }
            }
            .sheet(isPresented: $showingAddPlace) {
                PlaceSheet()
            }
        }
    }

    private var filterMenu: some View {
        Menu {
            Picker("Show", selection: Binding(get: { selectedCategory }, set: { selectCategory($0) })) {
                Text("All Places").tag(PlaceCategory?.none)
                ForEach(activeCategories) { category in
                    Label(category.displayName, systemImage: category.symbolName).tag(Optional(category))
                }
            }
        } label: {
            Label("Filter", systemImage: selectedCategory == nil
                  ? "line.3.horizontal.decrease"
                  : "line.3.horizontal.decrease.circle.fill")
        }
        .accessibilityValue(selectedCategory?.displayName ?? "All Places")
    }

    private func selectCategory(_ category: PlaceCategory?) {
        if reduceMotion {
            selectedCategory = category
        } else {
            withAnimation(AccessTheme.motion) {
                selectedCategory = category
            }
        }
    }
}

/// One place in a list, the same in the Journal and in Places.
struct PlaceRow: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let place: Place

    private var brief: PreparationBrief {
        PreparationEngine.makeBrief(for: place)
    }

    private var visitCountLabel: String {
        let count = place.visits.count
        return count == 1 ? "1 visit" : "\(count) visits"
    }

    private var visitMetadataText: String {
        if let last = brief.lastVisitedAt {
            return "\(visitCountLabel) • Last: \(last.formatted(date: .abbreviated, time: .omitted))"
        }
        return visitCountLabel
    }

    private var hasUncertainSupport: Bool {
        !brief.uncertainSupportWarnings.isEmpty
    }

    private var accessibilitySummary: String {
        var parts: [String] = [place.name]
        if place.isSampleData {
            parts.append("Sample data")
        }
        parts.append(visitCountLabel)
        if let last = brief.lastVisitedAt {
            parts.append("Last visited \(last.formatted(date: .abbreviated, time: .omitted))")
        }
        if hasUncertainSupport {
            parts.append("Help may not be there next time")
        }
        return parts.joined(separator: ", ")
    }

    var body: some View {
        HStack(alignment: .top, spacing: Space.m) {
            Image(systemName: place.category.symbolName)
                .font(.headline)
                .foregroundStyle(AccessTheme.primary)
                .frame(minWidth: 24, alignment: .center)
                .padding(.top, 2)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: Space.xs) {
                if dynamicTypeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: Space.s) {
                        placeTitleText
                        if place.isSampleData {
                            SampleDataBadge()
                        }
                    }
                } else {
                    HStack(alignment: .top, spacing: Space.s) {
                        placeTitleText
                        Spacer(minLength: 4)
                        if place.isSampleData {
                            SampleDataBadge()
                                .layoutPriority(1)
                        }
                    }
                }

                Text(visitMetadataText)
                    .font(.footnote)
                    .foregroundStyle(AccessTheme.secondaryText)

                if hasUncertainSupport {
                    HStack(alignment: .top, spacing: Space.s) {
                        Image(systemName: "exclamationmark.bubble.fill")
                            .font(.footnote)
                            .foregroundStyle(AccessTheme.uncertain)
                            .padding(.top, 1)
                            .accessibilityHidden(true)

                        Text("Help may not be there next time")
                            .font(.footnote)
                            .foregroundStyle(AccessTheme.uncertain)
                    }
                    .padding(.top, 1)
                }
            }
        }
        .padding(.vertical, 4)
        .alignmentGuide(.listRowSeparatorLeading) { dimensions in
            dimensions[.leading]
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilitySummary)
    }

    private var placeTitleText: some View {
        Text(place.name)
            .font(.headline)
            .foregroundStyle(.primary)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// Adds a place, or edits one the person added.
struct PlaceSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    private let editing: Place?

    @State private var name: String
    @State private var category: PlaceCategory
    @State private var notes: String
    @State private var saveErrorMessage: String?

    init(editing: Place? = nil) {
        self.editing = editing
        _name = State(initialValue: editing?.name ?? "")
        _category = State(initialValue: editing?.category ?? .other)
        _notes = State(initialValue: editing?.notes ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Place Details") {
                    PromptField("Name (e.g., Central Railway Station)", text: $name)
                    Picker("Category", selection: $category) {
                        ForEach(PlaceCategory.allCases) { item in
                            Label(item.displayName, systemImage: item.symbolName).tag(item)
                        }
                    }
                    .roomyPicker()
                    PromptField("General notes (optional)", text: $notes, axis: .vertical)
                        .lineLimit(2...4)
                }
            }
            .navigationTitle(editing == nil ? "New Place" : "Edit Place")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .alert("Could Not Save Place", isPresented: .init(
                get: { saveErrorMessage != nil },
                set: { if !$0 { saveErrorMessage = nil } }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(saveErrorMessage ?? "")
            }
        }
    }

    private func save() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let place = editing ?? Place(name: trimmed, isSampleData: false)
        if editing == nil { modelContext.insert(place) }
        place.name = trimmed
        place.category = category
        place.notes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        place.updatedAt = Date()
        do {
            try modelContext.save()
            dismiss()
        } catch {
            modelContext.rollback()
            saveErrorMessage = error.localizedDescription
        }
    }
}
