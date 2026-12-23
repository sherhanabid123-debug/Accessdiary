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
                        Label("No Saved Places Yet", systemImage: "mappin.slash")
                    } description: {
                        Text("Add places you visit regularly to build personal Before You Go guides.")
                    } actions: {
                        Button("Add Place") {
                            showingAddPlace = true
                        }
                        .buttonStyle(.borderedProminent)
                        .buttonBorderShape(.capsule)
                    }
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                } else {
                    Section {
                        categoryFilterStrip
                            .listRowInsets(EdgeInsets())
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)
                    }

                    if filteredPlaces.isEmpty {
                        ContentUnavailableView {
                            Label("No Matching Places", systemImage: "line.3.horizontal.decrease.circle")
                        } description: {
                            Text("No saved places match the current filter. Select All to view all saved places.")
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
                        ForEach(filteredPlaces) { place in
                            NavigationLink {
                                PlaceDetailView(place: place)
                            } label: {
                                PlaceListRow(place: place)
                            }
                        }
                    }
                }
            }
            .listSectionSpacing(Space.m)
            .safeAreaPadding(.bottom, Space.s)
            .navigationTitle("Places")
            .searchable(text: $searchText, prompt: "Search saved places")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingAddPlace = true
                    } label: {
                        Label("Add Place", systemImage: "plus")
                    }
                }
            }
            .sheet(isPresented: $showingAddPlace) {
                AddPlaceSheet()
            }
        }
    }

    private var categoryFilterStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Space.s) {
                filterButton(title: "All", category: nil)
                ForEach(activeCategories) { category in
                    filterButton(title: category.displayName, category: category)
                }
            }
        }
        .contentMargins(.trailing, Space.l, for: .scrollContent)
        // Lists clip their rows, so fade the edge instead of cutting a filter off sharply.
        .mask {
            HStack(spacing: 0) {
                Rectangle()
                LinearGradient(colors: [.black, .clear], startPoint: .leading, endPoint: .trailing)
                    .frame(width: Space.l)
            }
        }
    }

    private func filterButton(title: String, category: PlaceCategory?) -> some View {
        let isSelected = selectedCategory == category
        return Button {
            selectCategory(category)
        } label: {
            Text(title)
                .font(.subheadline.weight(.medium))
                .multilineTextAlignment(.center)
                .padding(.horizontal, Space.l)
                .padding(.vertical, Space.s)
                .frame(minHeight: 44)
                .foregroundStyle(isSelected ? .white : .primary)
                .background(
                    isSelected ? AccessTheme.primary : Color(.secondarySystemGroupedBackground),
                    in: Capsule()
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
        .accessibilityHint("Filters places by \(title).")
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

private struct PlaceListRow: View {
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
            parts.append("Previous assistance may be unavailable")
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

                        Text("Previous assistance may be unavailable.")
                            .font(.footnote.weight(.medium))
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

private struct AddPlaceSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @State private var name: String = ""
    @State private var category: PlaceCategory = .other
    @State private var notes: String = ""
    @State private var saveErrorMessage: String?

    var body: some View {
        NavigationStack {
            Form {
                Section("Place Details") {
                    TextField("Name (e.g., Central Railway Station)", text: $name)
                    Picker("Category", selection: $category) {
                        ForEach(PlaceCategory.allCases) { item in
                            Label(item.displayName, systemImage: item.symbolName).tag(item)
                        }
                    }
                    TextField("General notes (optional)", text: $notes, axis: .vertical)
                        .lineLimit(2...4)
                }
            }
            .navigationTitle("New Place")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !trimmed.isEmpty else { return }
                        let place = Place(
                            name: trimmed,
                            category: category,
                            notes: notes.trimmingCharacters(in: .whitespacesAndNewlines),
                            isSampleData: false
                        )
                        modelContext.insert(place)
                        do {
                            try modelContext.save()
                            dismiss()
                        } catch {
                            modelContext.delete(place)
                            saveErrorMessage = error.localizedDescription
                        }
                    }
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
}
