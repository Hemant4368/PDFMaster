import PDFKit
import SwiftUI

struct PrimaryButton: View {
    let title: String
    let systemImage: String?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            if let systemImage {
                Label(title, systemImage: systemImage)
                    .redButtonStyle()
            } else {
                Text(title)
                    .redButtonStyle()
            }
        }
    }
}

struct ToolCard: View {
    let tool: PDFTool

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                Image(systemName: tool.icon)
                    .font(.system(size: 24, weight: .bold))
                    .foregroundStyle(tool.accent)
                    .frame(width: 44, height: 44)
                    .background(tool.accent.opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                Spacer()
                if tool.isPremium {
                    Image(systemName: "crown.fill")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(AppTheme.primary)
                }
            }
            Text(tool.rawValue)
                .font(.system(.subheadline, design: .rounded, weight: .semibold))
                .foregroundStyle(.primary)
                .lineLimit(2)
                .minimumScaleFactor(0.85)
        }
        .frame(maxWidth: .infinity, minHeight: 112, alignment: .leading)
        .premiumCard(padding: 14)
    }
}

struct DocumentRow: View {
    let document: DocumentRecord
    let thumbnail: UIImage?
    let isSelectionMode: Bool
    let isSelected: Bool
    let action: () -> Void
    let toggleSelection: () -> Void
    let share: () -> Void
    let rename: () -> Void
    let duplicate: () -> Void
    let delete: () -> Void

    @State private var showStats = false

    var body: some View {
        Button {
            if isSelectionMode { toggleSelection() } else { action() }
        } label: {
            HStack(spacing: 16) {
                if isSelectionMode {
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .font(.title2)
                        .foregroundStyle(isSelected ? AppTheme.primary : .secondary.opacity(0.5))
                        .animation(.spring(response: 0.25, dampingFraction: 0.86), value: isSelected)
                }

                Group {
                    if let thumb = thumbnail {
                        Image(uiImage: thumb)
                            .resizable()
                            .scaledToFill()
                    } else {
                        Image(systemName: "doc.richtext.fill")
                            .font(.title2)
                            .foregroundStyle(AppTheme.primary)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .background(AppTheme.primary.opacity(0.08))
                    }
                }
                .frame(width: 48, height: 64)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

                VStack(alignment: .leading, spacing: 4) {
                    Text(document.title)
                        .font(.system(.subheadline, design: .rounded, weight: .semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Text("\(document.fileSize.formattedFileSize) • \(document.pageCount) page\(document.pageCount == 1 ? "" : "s")")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if !isSelectionMode {
                    Button(action: share) {
                        Image(systemName: "square.and.arrow.up")
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                    Menu {
                        Button { showStats = true } label: {
                            Label("Get Info", systemImage: "info.circle")
                        }
                        Button(action: rename) {
                            Label("Rename", systemImage: "pencil")
                        }
                        Button(action: duplicate) {
                            Label("Duplicate", systemImage: "plus.square.on.square")
                        }
                        Button(action: share) {
                            Label("Share", systemImage: "square.and.arrow.up")
                        }
                        Button(role: .destructive, action: delete) {
                            Label("Delete", systemImage: "trash")
                        }
                    } label: {
                        Image(systemName: "ellipsis")
                            .frame(width: 36, height: 36)
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.vertical, 8)
        .sheet(isPresented: $showStats) {
            DocumentStatsSheet(document: document)
        }
    }
}

struct EmptyStateView: View {
    let title: String
    let message: String
    let systemImage: String

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: systemImage)
                .font(.system(size: 42, weight: .semibold))
                .foregroundStyle(AppTheme.primary)
                .frame(width: 84, height: 84)
                .background(AppTheme.primary.opacity(0.1))
                .clipShape(Circle())
            Text(title)
                .font(.headline)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 36)
    }
}

struct LoadingOverlay: View {
    let title: String

    @State private var spinning = false
    @State private var pulsing = false
    @State private var dotCount = 0

    private static let subtitles = [
        "Please wait…",
        "This may take a moment…",
        "Almost done…",
        "Processing your document…",
    ]
    @State private var subtitleIndex = 0

    var body: some View {
        ZStack {
            Color.black.opacity(0.32).ignoresSafeArea()
            VStack(spacing: 20) {
                ZStack {
                    Circle()
                        .fill(AppTheme.primary.opacity(0.08))
                        .frame(width: 80, height: 80)
                        .scaleEffect(pulsing ? 1.18 : 1)
                        .animation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true), value: pulsing)

                    Circle()
                        .stroke(AppTheme.primary.opacity(0.18), lineWidth: 5)
                        .frame(width: 62, height: 62)

                    Circle()
                        .trim(from: 0, to: 0.72)
                        .stroke(AppTheme.primary, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                        .frame(width: 62, height: 62)
                        .rotationEffect(.degrees(spinning ? 360 : 0))
                        .animation(.linear(duration: 0.9).repeatForever(autoreverses: false), value: spinning)

                    Image(systemName: "doc.fill")
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundStyle(AppTheme.primary)
                }

                VStack(spacing: 6) {
                    Text(title)
                        .font(.headline)
                        .multilineTextAlignment(.center)
                    Text(Self.subtitles[subtitleIndex])
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .transition(.opacity.combined(with: .move(edge: .bottom)))
                        .id(subtitleIndex)
                        .animation(.easeInOut(duration: 0.4), value: subtitleIndex)
                }
            }
            .padding(.horizontal, 32)
            .padding(.vertical, 28)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .shadow(color: .black.opacity(0.18), radius: 24, y: 10)
        }
        .task {
            spinning = true
            pulsing = true
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(2.2))
                withAnimation {
                    subtitleIndex = (subtitleIndex + 1) % Self.subtitles.count
                }
            }
        }
    }
}

// MARK: - Office Preview
struct OfficePreviewSheet: View {
    let url: URL
    let dismiss: () -> Void

    var body: some View {
        NavigationStack {
            QLPreviewControllerView(url: url)
                .ignoresSafeArea()
                .navigationTitle(url.lastPathComponent)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("Done") { dismiss() }
                    }
                }
        }
    }
}

// MARK: - Document Stats Sheet
struct DocumentStatsSheet: View {
    let document: DocumentRecord
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section("Basic Info") {
                    LabeledContent("Name", value: document.title)
                    LabeledContent("File Name", value: document.fileName)
                    LabeledContent("Size", value: document.fileSize.formattedFileSize)
                    LabeledContent("Pages", value: "\(document.pageCount)")
                }
                Section("Dates") {
                    LabeledContent("Created", value: document.createdAt.formatted(date: .abbreviated, time: .shortened))
                    LabeledContent("Modified", value: document.updatedAt.formatted(date: .abbreviated, time: .shortened))
                }
                Section("Location") {
                    Text(FileStorageService.fileURL(for: document.fileName).path)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Document Info")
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
