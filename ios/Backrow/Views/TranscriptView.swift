import SwiftUI

/// The full transcript or source text, with the recording's player when there is one.
struct TranscriptView: View {
    let pack: SavedPack

    @Environment(\.dismiss) private var dismiss
    @StateObject private var player = AudioPlayer()
    @State private var query = ""

    private var paragraphs: [String] {
        // Transcripts come as one long run; break them every few sentences so they're readable.
        let raw = pack.sourceText
        if raw.contains("\n\n") {
            return raw.components(separatedBy: "\n\n").filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        }
        var out: [String] = []
        var current = ""
        var sentences = 0
        raw.enumerateSubstrings(in: raw.startIndex..., options: .bySentences) { sentence, _, _, _ in
            guard let sentence else { return }
            current += sentence
            sentences += 1
            if sentences == 4 {
                out.append(current.trimmingCharacters(in: .whitespaces))
                current = ""
                sentences = 0
            }
        }
        if !current.trimmingCharacters(in: .whitespaces).isEmpty { out.append(current.trimmingCharacters(in: .whitespaces)) }
        return out
    }

    private var shown: [String] {
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return paragraphs }
        return paragraphs.filter { $0.localizedCaseInsensitiveContains(q) }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Space.l) {
                    if pack.audioFile != nil, player.isAvailable {
                        playerCard
                    }
                    if pack.sourceText.isEmpty {
                        Text("This PDF was scanned pages, so there's no text to show. The notes were written from the pages themselves.")
                            .font(.smallText)
                            .foregroundStyle(Theme.inkSecondary)
                    } else {
                        MetaLabel(query.isEmpty ? "\(paragraphs.count) paragraphs" : "\(shown.count) matches")
                        ForEach(Array(shown.enumerated()), id: \.offset) { _, paragraph in
                            Text(paragraph)
                                .font(.bodyText)
                                .foregroundStyle(Theme.ink)
                                .fixedSize(horizontal: false, vertical: true)
                                .textSelection(.enabled)
                        }
                    }
                }
                .padding(Theme.Space.screen)
            }
            .screenBackground()
            .searchable(text: $query, prompt: "Search the transcript")
            .navigationTitle(pack.source == .pdf ? "Source text" : "Transcript")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
                if !pack.sourceText.isEmpty {
                    ToolbarItem(placement: .topBarLeading) {
                        ShareLink(item: pack.sourceText) { Image(systemName: "square.and.arrow.up") }
                    }
                }
            }
        }
        .onAppear { if let file = pack.audioFile { player.load(fileName: file) } }
        .onDisappear { player.stop() }
    }

    private var playerCard: some View {
        VStack(alignment: .leading, spacing: Theme.Space.l) {
            HStack {
                MetaLabel("Recording", color: Theme.onHeroSecondary)
                Spacer()
                MetaLabel("\(TimeText.clock(player.current)) / \(TimeText.clock(player.duration))", color: Theme.onHeroSecondary)
            }
            ProgressBar(value: player.duration > 0 ? player.current / player.duration : 0)
            HStack(spacing: Theme.Space.xl) {
                Button { player.skip(by: -15) } label: {
                    Image(systemName: "gobackward.15").font(.system(size: 20, weight: .light)).foregroundStyle(Theme.onHero)
                }
                .accessibilityLabel("Back 15 seconds")
                Button { player.toggle() } label: {
                    Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 18))
                        .foregroundStyle(Color.white)
                        .frame(width: 52, height: 52)
                        .background(Circle().fill(Theme.accent))
                }
                .accessibilityLabel(player.isPlaying ? "Pause" : "Play")
                Button { player.skip(by: 15) } label: {
                    Image(systemName: "goforward.15").font(.system(size: 20, weight: .light)).foregroundStyle(Theme.onHero)
                }
                .accessibilityLabel("Forward 15 seconds")
            }
            .frame(maxWidth: .infinity)
        }
        .heroCardStyle()
    }
}
