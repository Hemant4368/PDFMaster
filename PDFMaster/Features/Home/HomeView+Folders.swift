import SwiftUI

extension HomeView {
    var folders: [String] {
        Array(Set(documents.compactMap { $0.folder })).sorted()
    }

    func folderChip(_ title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(isSelected ? .semibold : .regular))
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(isSelected ? AppTheme.primary : Color(.systemGray5))
                .foregroundStyle(isSelected ? .white : .primary)
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    func moveSelected(to folder: String?) {
        let selected = selectedDocuments()
        guard !selected.isEmpty else { return }
        for document in selected {
            document.folder = folder
            document.updatedAt = .now
        }
        withAnimation {
            selectedDocumentIDs.removeAll()
            isEditingFiles = false
        }
        try? modelContext.save()
    }
}
