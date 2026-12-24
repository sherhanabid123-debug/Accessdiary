import SwiftData
import SwiftUI

extension PersistentModel {
    /// True once the record was deleted, perhaps from another tab. Reading it after that can crash the app.
    var isGone: Bool {
        isDeleted || modelContext == nil
    }
}

/// A page about one saved record. It stops showing the record as soon as it is deleted, even from another tab.
struct RecordPage<Record: PersistentModel, Content: View>: View {
    let record: Record
    @ViewBuilder let content: () -> Content
    @State private var wasDeleted = false

    var body: some View {
        Group {
            if wasDeleted || record.isGone {
                DeletedRecordView()
            } else {
                content()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: ModelContext.didSave)) { _ in
            if record.isGone { wasDeleted = true }
        }
    }
}

private struct DeletedRecordView: View {
    var body: some View {
        ContentUnavailableView("No Longer Here", systemImage: "trash", description: Text("This was deleted."))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(.systemGroupedBackground))
    }
}
