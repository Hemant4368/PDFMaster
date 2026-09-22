import SwiftUI
import SwiftData

struct BookmarksListSheet: View {
    let document: DocumentRecord
    @Binding var currentPageIndex: Int
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                if document.bookmarks.isEmpty {
                    ContentUnavailableView("No Bookmarks", systemImage: "bookmark.slash", description: Text("Tap the bookmark icon while reading to save pages here."))
                } else {
                    ForEach(document.bookmarks, id: \.self) { index in
                        Button {
                            currentPageIndex = index
                            dismiss()
                        } label: {
                            HStack {
                                Text("Page \(index + 1)")
                                    .foregroundStyle(.primary)
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .onDelete { offsets in
                        document.bookmarks.remove(atOffsets: offsets)
                        document.updatedAt = .now
                    }
                }
            }
            .navigationTitle("Bookmarks")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
