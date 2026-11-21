import AVFoundation
import SwiftUI
import UniformTypeIdentifiers

/// Home: record or import, then every saved pack.
struct LibraryView: View {
    @EnvironmentObject private var app: AppState
    @EnvironmentObject private var library: Library
    @EnvironmentObject private var purchases: PurchaseManager

    @State private var path: [UUID] = []
    @State private var course: String?
    @State private var importKind: ImportKind = .audio
    @State private var isImporting = false
    @State private var isPasting = false
    @State private var errorMessage: String?
    @State private var renaming: SavedPack?
    @State private var newTitle = ""

    private enum ImportKind {
        case audio, pdf

        var types: [UTType] {
            switch self {
            case .audio: return [.audio, .mpeg4Audio, .mp3, .wav, .aiff]
            case .pdf: return [.pdf]
            }
        }
    }

    private var shown: [SavedPack] {
        guard let course else { return library.packs }
        return library.packs.filter { $0.payload.course == course }
    }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Space.xl) {
                    ScreenHeader(meta: "\(MetaDate.today) · \(library.packs.count) \(library.packs.count == 1 ? "pack" : "packs")",
                                 title: "Library")
                    recordCard
                    importRow
                    if library.packs.isEmpty {
                        emptyState
                    } else {
                        if library.courses.count > 1 { courseFilter }
                        VStack(spacing: 10) {
                            ForEach(shown) { pack in
                                NavigationLink(value: pack.id) { PackRow(pack: pack) }
                                    .buttonStyle(.plain)
                                    .contextMenu {
                                        Button { newTitle = pack.title; renaming = pack } label: { Label("Rename", systemImage: "pencil") }
                                        Button(role: .destructive) { library.delete(id: pack.id) } label: { Label("Delete", systemImage: "trash") }
                                    }
                            }
                        }
                    }
                }
                .padding(.horizontal, Theme.Space.screen)
                .padding(.top, Theme.Space.s)
                .padding(.bottom, Theme.tabBarClearance)
            }
            .screenBackground()
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: UUID.self) { id in
                PackView(packID: id)
            }
        }
        .fileImporter(isPresented: $isImporting, allowedContentTypes: importKind.types) { result in
            handleImport(result)
        }
        .sheet(isPresented: $isPasting) {
            PasteTextView { title, text in
                isPasting = false
                present(PackRequest(source: .text, text: text, title: title))
            }
        }
        .alert("Couldn't open that", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
        .alert("Rename pack", isPresented: Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } })) {
            TextField("Title", text: $newTitle)
            Button("Save") { if let renaming { library.rename(id: renaming.id, to: newTitle) } }
            Button("Cancel", role: .cancel) {}
        }
        .onChange(of: app.openPackID) { _, id in
            guard let id else { return }
            app.selectedTab = .library
            path = [id]
            app.openPackID = nil
        }
    }

    // MARK: Sections

    private var recordCard: some View {
        VStack(alignment: .leading, spacing: Theme.Space.l) {
            HStack {
                HStack(spacing: 6) {
                    StatusDot(color: Theme.ok)
                    MetaLabel("Mic ready", color: Theme.onHeroSecondary)
                }
                Spacer()
                MetaLabel("Up to 3 h", color: Theme.onHeroTertiary)
            }
            VStack(alignment: .leading, spacing: 6) {
                Text("Record a lecture")
                    .font(.heroTitle)
                    .foregroundStyle(Theme.onHero)
                Text("Put your phone near the front, face up. It keeps recording with the screen locked.")
                    .font(.smallText)
                    .foregroundStyle(Theme.onHeroSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Button("Start recording") {
                guard UsageGate.allowsNewPack(app: app, library: library, purchases: purchases) else { return }
                app.isRecording = true
            }
            .buttonStyle(PrimaryButtonStyle(icon: "mic", status: UsageGate.status(library: library, purchases: purchases), inverted: true))
        }
        .heroCardStyle()
    }

    private var importRow: some View {
        HStack(spacing: 10) {
            ImportTile(symbol: "waveform", title: "Audio file") { startImport(.audio) }
            ImportTile(symbol: "doc.text", title: "PDF or slides") { startImport(.pdf) }
            ImportTile(symbol: "text.alignleft", title: "Paste text") {
                guard UsageGate.allowsNewPack(app: app, library: library, purchases: purchases) else { return }
                isPasting = true
            }
        }
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: Theme.Space.m) {
            CardTitle("No packs yet")
            Text("Record your next class, or open a sample to see what a pack looks like: notes, a mind map, flashcards, a quiz and Ask.")
                .font(.smallText)
                .foregroundStyle(Theme.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Button("Open a sample lecture") { openSample() }
                .buttonStyle(SecondaryButtonStyle())
        }
        .cardStyle()
    }

    private var courseFilter: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                FilterChip(title: "All", isSelected: course == nil) { course = nil }
                ForEach(library.courses, id: \.self) { name in
                    FilterChip(title: name, isSelected: course == name) { course = name }
                }
            }
        }
    }

    // MARK: Actions

    private func startImport(_ kind: ImportKind) {
        guard UsageGate.allowsNewPack(app: app, library: library, purchases: purchases) else { return }
        importKind = kind
        isImporting = true
    }

    private func handleImport(_ result: Result<URL, Error>) {
        guard case .success(let url) = result else { return }
        switch importKind {
        case .pdf:
            do {
                let prepared = try PDFTools.prepare(url: url)
                present(PackRequest(source: .pdf, pdf: prepared, title: prepared.name))
            } catch {
                errorMessage = error.localizedDescription
            }
        case .audio:
            Task {
                do {
                    let (file, duration) = try await copyAudio(from: url)
                    present(PackRequest(source: .audioFile, audioFile: file, duration: duration,
                                        title: url.deletingPathExtension().lastPathComponent))
                } catch {
                    errorMessage = "That audio file couldn't be copied. Try an .m4a, .mp3 or .wav file."
                }
            }
        }
    }

    /// Opens the processing screen once the paste sheet or file picker has finished closing,
    /// so the two presentations don't collide.
    private func present(_ request: PackRequest) {
        Task {
            try? await Task.sleep(nanoseconds: 450_000_000)
            app.activeRequest = request
        }
    }

    /// Copies an imported audio file into Documents/audio and reads its length.
    private func copyAudio(from url: URL) async throws -> (String, TimeInterval) {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        let ext = url.pathExtension.isEmpty ? "m4a" : url.pathExtension.lowercased()
        let name = "import-\(UUID().uuidString.prefix(8)).\(ext)"
        let destination = Library.audioDirectory.appendingPathComponent(name)
        try FileManager.default.copyItem(at: url, to: destination)
        let seconds = (try? await AVURLAsset(url: destination).load(.duration).seconds) ?? 0
        return (name, seconds.isFinite ? seconds : 0)
    }

    private func openSample() {
        let pack = SavedPack(id: UUID(), createdAt: Date(), source: .recording, duration: 49 * 60 + 12,
                             sourceText: DemoContent.sampleTranscript, payload: DemoContent.economics)
        library.add(pack, countsAsFree: false)
        path = [pack.id]
    }
}

// MARK: - Pieces

private struct ImportTile: View {
    let symbol: String
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: Theme.Space.l) {
                Image(systemName: symbol)
                    .font(.system(size: 15, weight: .light))
                    .foregroundStyle(Theme.ink)
                    .frame(width: 34, height: 34)
                    .overlay(Circle().strokeBorder(Theme.hairline, lineWidth: 1))
                Text(title)
                    .font(.smallStrong)
                    .foregroundStyle(Theme.ink)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(14)
            .frame(maxWidth: .infinity, minHeight: 104, alignment: .topLeading)
            .background(RoundedRectangle(cornerRadius: Theme.Radius.inner, style: .continuous).fill(Theme.surface))
            .overlay(RoundedRectangle(cornerRadius: Theme.Radius.inner, style: .continuous).strokeBorder(Theme.hairline, lineWidth: 1))
            .contentShape(RoundedRectangle(cornerRadius: Theme.Radius.inner, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

struct FilterChip: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.smallStrong)
                .foregroundStyle(isSelected ? Theme.onHero : Theme.ink)
                .padding(.horizontal, 14)
                .frame(height: 34)
                .background(Capsule().fill(isSelected ? Theme.ink : Theme.surface))
                .overlay(Capsule().strokeBorder(isSelected ? Color.clear : Theme.hairline, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

private struct PackRow: View {
    let pack: SavedPack

    var body: some View {
        HStack(alignment: .center, spacing: Theme.Space.l) {
            VStack(alignment: .leading, spacing: 6) {
                MetaLabel("\(pack.payload.course) · \(pack.metaLine)")
                    .lineLimit(1)
                Text(pack.title)
                    .font(.cardTitle)
                    .foregroundStyle(Theme.ink)
                    .multilineTextAlignment(.leading)
                    .lineLimit(2)
                MetaLabel("\(pack.payload.sections.count) sections · \(pack.payload.flashcards.count) cards", color: Theme.inkTertiary)
            }
            Spacer(minLength: 0)
            VStack(alignment: .trailing, spacing: 2) {
                MetricText(value: "\(pack.mastery)", unit: "%", size: 30)
                MetaLabel("Known", color: Theme.inkTertiary)
            }
        }
        .cardStyle(padding: Theme.Space.l)
        .contentShape(RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
    }
}

/// Paste notes, a transcript from elsewhere, or an article.
struct PasteTextView: View {
    let onSubmit: (String, String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var text = ""
    @FocusState private var focused: Bool

    private var ready: Bool { text.trimmingCharacters(in: .whitespacesAndNewlines).count >= 200 }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: Theme.Space.l) {
                TextField("Title (optional)", text: $title)
                    .font(.bodyStrong)
                    .padding(14)
                    .background(RoundedRectangle(cornerRadius: Theme.Radius.small, style: .continuous).fill(Theme.surface))
                    .overlay(RoundedRectangle(cornerRadius: Theme.Radius.small, style: .continuous).strokeBorder(Theme.hairline, lineWidth: 1))
                ZStack(alignment: .topLeading) {
                    if text.isEmpty {
                        Text("Paste class notes, a transcript or a reading")
                            .font(.bodyText)
                            .foregroundStyle(Theme.inkTertiary)
                            .padding(.horizontal, 18)
                            .padding(.vertical, 20)
                    }
                    TextEditor(text: $text)
                        .font(.bodyText)
                        .scrollContentBackground(.hidden)
                        .padding(10)
                        .focused($focused)
                }
                .background(RoundedRectangle(cornerRadius: Theme.Radius.inner, style: .continuous).fill(Theme.surface))
                .overlay(RoundedRectangle(cornerRadius: Theme.Radius.inner, style: .continuous).strokeBorder(Theme.hairline, lineWidth: 1))
                HStack {
                    MetaLabel("\(text.count) characters")
                    Spacer()
                    if !ready { MetaLabel("At least 200", color: Theme.inkTertiary) }
                }
                Button("Make my pack") {
                    onSubmit(title.trimmingCharacters(in: .whitespacesAndNewlines),
                             String(text.prefix(AppConfig.maxTextCharacters)))
                }
                .buttonStyle(PrimaryButtonStyle(icon: "arrow.right", status: "1 pack"))
                .disabled(!ready)
            }
            .padding(Theme.Space.screen)
            .screenBackground()
            .navigationTitle("Paste text")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .keyboard) {
                    HStack { Spacer(); Button("Done") { focused = false } }
                }
            }
        }
    }
}
