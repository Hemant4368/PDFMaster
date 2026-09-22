import PDFKit
import SwiftData
import SwiftUI

struct HomeView: View {
    @Binding var showScanner: Bool
    @Environment(\.modelContext) var modelContext
    @EnvironmentObject private var shareInbox: ShareInbox
    @Query(sort: \DocumentRecord.updatedAt, order: .reverse) var documents: [DocumentRecord]
    @StateObject private var viewModel = HomeViewModel()
    @State private var showImporter = false
    @State private var selectedTool: PDFTool?
    @State private var renamingDocument: DocumentRecord?
    @State private var renameTitle = ""
    @State var isEditingFiles = false
    @State var selectedDocumentIDs = Set<UUID>()
    @State private var sortByName = false
    @State private var selectedFolder: String?
    @State private var showMoveToFolder = false
    @State private var newFolderName = ""
    @State private var showNewFolderAlert = false

    var body: some View {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    header
                    HStack(spacing: 12) {
                        PrimaryButton(title: "Import", systemImage: "square.and.arrow.down") {
                            showImporter = true
                        }
                        Button {
                            pasteFromClipboard()
                        } label: {
                            Label("Paste", systemImage: "doc.on.clipboard")
                                .font(.headline)
                                .foregroundStyle(AppTheme.primary)
                                .frame(maxWidth: .infinity)
                                .frame(height: 54)
                                .background(AppTheme.primary.opacity(0.1))
                                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }
                    }
                    quickTools
                    recentFiles
                }
                .padding(20)
            }
            .background(Color(.systemGroupedBackground).ignoresSafeArea())
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    if !documents.isEmpty {
                        Button(isEditingFiles ? "Cancel" : "Edit") {
                            withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                                isEditingFiles.toggle()
                                selectedDocumentIDs.removeAll()
                            }
                        }
                        .foregroundStyle(AppTheme.primary)
                    }
                }
            }
            .refreshable { viewModel.loadThumbnails(for: documents) }
            .navigationDestination(item: $viewModel.pickedDocument) { document in
                PDFViewerView(document: document)
            }
            .navigationDestination(item: $selectedTool) { tool in
                ToolRouterView(tool: tool)
            }
            .sheet(isPresented: $showImporter) {
                DocumentPickerView(allowsMultipleSelection: true) { urls in
                    viewModel.importFiles(urls, modelContext: modelContext)
                }
            }
            .sheet(item: $viewModel.sharePayload) { payload in
                ShareSheet(items: payload.urls)
            }
            .alert("Rename File", isPresented: renameAlertBinding) {
                TextField("File name", text: $renameTitle)
                Button("Cancel", role: .cancel) {
                    renamingDocument = nil
                    renameTitle = ""
                }
                Button("Save") {
                    if let renamingDocument {
                        viewModel.rename(renamingDocument, to: renameTitle, modelContext: modelContext)
                    }
                    renamingDocument = nil
                    renameTitle = ""
                }
                .disabled(renameTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            } message: {
                Text("Enter a new name for this PDF.")
            }
            .overlay {
                if viewModel.isImporting { LoadingOverlay(title: "Importing files") }
            }
            .overlay(alignment: .bottom) {
                if isEditingFiles {
                    selectionActionBar
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .alert("PDF Converter", isPresented: .constant(viewModel.errorMessage != nil)) {
                Button("OK") { viewModel.errorMessage = nil }
            } message: {
                Text(viewModel.errorMessage ?? "")
            }
            .confirmationDialog("Move to Folder", isPresented: $showMoveToFolder, titleVisibility: .visible) {
                Button("New Folder...") {
                    showNewFolderAlert = true
                }
                if selectedFolder != nil {
                    Button("Remove from Folder") { moveSelected(to: nil) }
                }
                ForEach(folders, id: \.self) { folder in
                    if folder != selectedFolder {
                        Button(folder) { moveSelected(to: folder) }
                    }
                }
                Button("Cancel", role: .cancel) {}
            }
            .alert("New Folder", isPresented: $showNewFolderAlert) {
                TextField("Folder Name", text: $newFolderName)
                Button("Cancel", role: .cancel) { newFolderName = "" }
                Button("Create") {
                    let name = newFolderName.trimmingCharacters(in: .whitespaces)
                    if !name.isEmpty { moveSelected(to: name) }
                    newFolderName = ""
                }
            }
            .onAppear { viewModel.loadThumbnails(for: documents) }
            .onChange(of: documents) { _, newValue in viewModel.loadThumbnails(for: newValue) }
            .searchable(text: $viewModel.query, prompt: "Search files")
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 8) {
                
                Text("Scan Your Documents")
                    .font(
                        .system(
                            size: 26,
                            weight: .bold,
                            design: .rounded
                        )
                    )
                    .foregroundStyle(.primary)
                
                Text("Scan, edit, convert, sign & secure PDFs instantly")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            Spacer()
            Button { showScanner = true } label: {
                Image(systemName: "camera.viewfinder")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(.white)
                    .frame(width: 46, height: 46)
                    .background(AppTheme.redGradient)
                    .clipShape(Circle())
            }
        }
    }

    private var quickTools: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Quick Tools")
                .font(.headline)
                .foregroundStyle(AppTheme.primary)
            HStack(spacing: 12) {
                quickToolButton(.imageToPDF, icon: "photo")
                quickToolButton(.merge, icon: "doc.on.doc")
                quickToolButton(.editPDF, icon: "pencil.and.outline")
                quickToolButton(.signature, icon: "signature")
            }
        }
    }

    private func quickToolButton(_ tool: PDFTool, icon: String) -> some View {
        Button {
            selectedTool = tool
        } label: {
            VStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.title2)
                    .foregroundStyle(AppTheme.primary)
                    .frame(height: 32)
                Text(tool.rawValue)
                    .font(.system(size: 10, weight: .medium))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(Color(.secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .shadow(color: .black.opacity(0.04), radius: 4, y: 2)
        }
        .buttonStyle(.plain)
    }

    private var recentFiles: some View {
        VStack(alignment: .leading, spacing: 12) {
            let base = viewModel.filtered(documents).filter { $0.folder == selectedFolder }
            let filtered = sortByName
                ? base.sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
                : base
            
            ScrollView(.horizontal, showsIndicators: false) {
                HStack {
                    folderChip("All Files", isSelected: selectedFolder == nil) { selectedFolder = nil }
                    ForEach(folders, id: \.self) { folder in
                        folderChip(folder, isSelected: selectedFolder == folder) { selectedFolder = folder }
                    }
                }
                .padding(.horizontal, 2)
            }

            HStack {
                Text(selectedFolder ?? "All Files")
                    .font(.headline)
                    .foregroundStyle(AppTheme.primary)
                Spacer()
                if isEditingFiles && !filtered.isEmpty {
                    Button(selectedDocumentIDs.count == filtered.count ? "Deselect All" : "Select All") {
                        withAnimation {
                            if selectedDocumentIDs.count == filtered.count {
                                selectedDocumentIDs.removeAll()
                            } else {
                                selectedDocumentIDs = Set(filtered.map(\.id))
                            }
                        }
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppTheme.primary)
                } else {
                    Button {
                        withAnimation { sortByName.toggle() }
                    } label: {
                        Label(sortByName ? "A–Z" : "Recent", systemImage: sortByName ? "textformat.abc" : "clock")
                            .font(.caption.weight(.semibold))
                    }
                    .foregroundStyle(AppTheme.primary)
                }
            }
            if filtered.isEmpty {
                EmptyStateView(title: "No files yet", message: "Import a PDF or tap the scanner to create your first document.", systemImage: "doc.badge.plus")
                    .premiumCard()
            } else {
                VStack(spacing: 0) {
                    ForEach(filtered) { document in
                        DocumentRow(
                            document: document,
                            thumbnail: viewModel.thumbnails[document.id],
                            isSelectionMode: isEditingFiles,
                            isSelected: selectedDocumentIDs.contains(document.id),
                            action: { viewModel.pickedDocument = document },
                            toggleSelection: { toggleSelection(for: document) },
                            share: { viewModel.share(document) },
                            rename: { beginRename(document) },
                            duplicate: { viewModel.duplicate(document, modelContext: modelContext) },
                            delete: { viewModel.delete(document, modelContext: modelContext) }
                        )
                        .contextMenu {
                            if isEditingFiles {
                                Button(selectedDocumentIDs.contains(document.id) ? "Deselect" : "Select") {
                                    toggleSelection(for: document)
                                }
                            } else {
                                Button("Rename") { beginRename(document) }
                                Button("Duplicate") { viewModel.duplicate(document, modelContext: modelContext) }
                                Button("Share") { viewModel.share(document) }
                                Button("Delete", role: .destructive) { viewModel.delete(document, modelContext: modelContext) }
                            }
                        }
                        if document.id != filtered.last?.id { Divider() }
                    }
                }
                .premiumCard(padding: 12)
            }
        }
    }

    private var selectionActionBar: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(selectedDocumentIDs.count) selected")
                    .font(.headline)
            }
            Spacer()

            if selectedDocumentIDs.count >= 2 {
                Button {
                    mergeSelectedDocuments()
                } label: {
                    Image(systemName: "doc.on.doc")
                        .font(.system(size: 18, weight: .bold))
                        .frame(width: 44, height: 44)
                }
                .foregroundStyle(AppTheme.primary)
            }

            Button {
                showMoveToFolder = true
            } label: {
                Image(systemName: "folder")
                    .font(.system(size: 18, weight: .bold))
                    .frame(width: 44, height: 44)
            }
            .disabled(selectedDocumentIDs.isEmpty)
            .foregroundStyle(selectedDocumentIDs.isEmpty ? .secondary : AppTheme.primary)

            Button {
                shareSelectedDocuments()
            } label: {
                Image(systemName: "square.and.arrow.up")
                    .font(.system(size: 18, weight: .bold))
                    .frame(width: 44, height: 44)
            }
            .disabled(selectedDocumentIDs.isEmpty)
            .foregroundStyle(selectedDocumentIDs.isEmpty ? .secondary : AppTheme.primary)

            Button(role: .destructive) {
                deleteSelectedDocuments()
            } label: {
                Image(systemName: "trash")
                    .font(.system(size: 18, weight: .bold))
                    .frame(width: 44, height: 44)
            }
            .disabled(selectedDocumentIDs.isEmpty)
        }
        .padding(14)
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .shadow(color: .black.opacity(0.16), radius: 18, y: 8)
        .padding(.horizontal, 18)
        .padding(.bottom, 88)
    }

    private var renameAlertBinding: Binding<Bool> {
        Binding(
            get: { renamingDocument != nil },
            set: { isPresented in
                if !isPresented {
                    renamingDocument = nil
                    renameTitle = ""
                }
            }
        )
    }

    private func beginRename(_ document: DocumentRecord) {
        renamingDocument = document
        renameTitle = document.title
    }

    private func toggleSelection(for document: DocumentRecord) {
        withAnimation(.spring(response: 0.25, dampingFraction: 0.86)) {
            if selectedDocumentIDs.contains(document.id) {
                selectedDocumentIDs.remove(document.id)
            } else {
                selectedDocumentIDs.insert(document.id)
            }
        }
    }

    func selectedDocuments() -> [DocumentRecord] {
        documents.filter { selectedDocumentIDs.contains($0.id) }
    }

    private func shareSelectedDocuments() {
        let selected = selectedDocuments()
        guard !selected.isEmpty else { return }
        viewModel.share(selected)
    }

    private func deleteSelectedDocuments() {
        let selected = selectedDocuments()
        guard !selected.isEmpty else { return }
        viewModel.delete(selected, modelContext: modelContext)
        withAnimation {
            selectedDocumentIDs.removeAll()
            isEditingFiles = false
        }
    }

    private func mergeSelectedDocuments() {
        let selected = selectedDocuments()
        guard selected.count >= 2 else { return }
        let urls = selected.map { FileStorageService.fileURL(for: $0.fileName) }
        shareInbox.set(tool: .merge, urls: urls)
        withAnimation {
            selectedDocumentIDs.removeAll()
            isEditingFiles = false
        }
    }

    private func pasteFromClipboard() {
        if UIPasteboard.general.hasStrings, let text = UIPasteboard.general.string {
            Task {
                viewModel.isImporting = true
                defer { viewModel.isImporting = false }
                do {
                    let data = try TextPDFRenderer.render(text: text, fontFamily: .systemDefault, fontSize: 14, margin: .small)
                    _ = try await SaveDocumentHelper.savePDF(data: data, title: "Pasted Text", modelContext: modelContext)
                } catch {
                    viewModel.errorMessage = error.localizedDescription
                }
            }
        } else if UIPasteboard.general.hasImages, let image = UIPasteboard.general.image {
            Task {
                viewModel.isImporting = true
                defer { viewModel.isImporting = false }
                do {
                    let data = try await PDFProcessingService.shared.makePDF(from: [image], quality: .balanced, orientation: .portrait, pageSize: .a4, margin: .small)
                    _ = try await SaveDocumentHelper.savePDF(data: data, title: "Pasted Image", modelContext: modelContext)
                } catch {
                    viewModel.errorMessage = error.localizedDescription
                }
            }
        } else {
            viewModel.errorMessage = "Clipboard is empty or contains unsupported content."
        }
    }
}

#Preview {
    HomeView(showScanner: .constant(false))
}
