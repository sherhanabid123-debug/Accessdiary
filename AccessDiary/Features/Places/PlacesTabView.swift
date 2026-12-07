import AccessDiaryCore
import SwiftData
import SwiftUI

struct PlacesTabView: View {
    @Environment(\.modelContext) private var modelContext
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

    var body: some View {
        NavigationStack {
            List {
                if places.isEmpty {
                    ContentUnavailableView(
                        "No Saved Places Yet",
                        systemImage: "mappin.slash",
                        description: Text("Add places you visit regularly to build personal Before You Go guides.")
                    )
                    .listRowBackground(Color.clear)
                } else {
                    categoryFilterStrip
                        .listRowInsets(EdgeInsets(top: 4, leading: 16, bottom: 4, trailing: 16))
                        .listRowBackground(Color.clear)

                    ForEach(filteredPlaces) { place in
                        NavigationLink {
                            PlaceDetailView(place: place)
                        } label: {
                            PlaceListRow(place: place)
                        }
                    }
                }
            }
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
            HStack(spacing: 8) {
                filterButton(title: "All", category: nil)
                ForEach(PlaceCategory.allCases) { category in
                    if places.contains(where: { $0.category == category }) {
                        filterButton(title: category.displayName, category: category)
                    }
                }
            }
            .padding(.vertical, 4)
        }
    }

    private func filterButton(title: String, category: PlaceCategory?) -> some View {
        let isSelected = selectedCategory == category
        return Button {
            selectedCategory = category
        } label: {
            Text(title)
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .foregroundStyle(isSelected ? .white : .primary)
                .background(
                    isSelected ? AccessTheme.primary : Color(.secondarySystemGroupedBackground),
                    in: Capsule()
                )
        }
        .buttonStyle(.plain)
        .frame(minHeight: 36)
    }
}

private struct PlaceListRow: View {
    let place: Place

    private var brief: PreparationBrief {
        PreparationEngine.makeBrief(for: place)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Label(place.name, systemImage: place.category.symbolName)
                    .font(.headline)
                Spacer()
                if place.isSampleData {
                    SampleDataBadge()
                }
            }

            HStack(spacing: 10) {
                Text("\(place.visits.count) visit(s)")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                if let last = brief.lastVisitedAt {
                    Text("Last: \(last.formatted(date: .abbreviated, time: .omitted))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            if !brief.uncertainSupportWarnings.isEmpty {
                Label(
                    "\(brief.uncertainSupportWarnings.count) uncertain support note(s) to check before going",
                    systemImage: "exclamationmark.bubble.fill"
                )
                .font(.caption.weight(.medium))
                .foregroundStyle(AccessTheme.uncertain)
            }
        }
        .padding(.vertical, 4)
    }
}

private struct AddPlaceSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @State private var name: String = ""
    @State private var category: PlaceCategory = .other
    @State private var notes: String = ""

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
                        try? modelContext.save()
                        dismiss()
                    }
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}
