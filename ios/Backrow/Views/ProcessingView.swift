import SwiftUI

/// Turns a request into a saved pack: transcribe on the phone (for audio), then write the notes.
struct ProcessingView: View {
    let request: PackRequest

    @EnvironmentObject private var app: AppState
    @EnvironmentObject private var library: Library
    @EnvironmentObject private var purchases: PurchaseManager
    @Environment(\.dismiss) private var dismiss

    private enum Stage: Equatable {
        case transcribing(Double)
        case writing
        case failed(String)
    }

    @State private var stage: Stage = .writing
    @State private var transcript: String?
    @State private var usedSampleTranscript = false
    @State private var startedWriting = Date()
    @State private var work: Task<Void, Never>?

    private var isAudio: Bool { request.source == .recording || request.source == .audioFile }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xl) {
            HStack {
                Button { cancel() } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Theme.ink)
                        .frame(width: 32, height: 32)
                        .overlay(Circle().strokeBorder(Theme.hairline, lineWidth: 1))
                }
                .accessibilityLabel("Close")
                Spacer()
                MetaLabel(sourceLine)
            }
            .padding(.top, Theme.Space.l)

            Spacer(minLength: 0)

            switch stage {
            case .transcribing(let progress):
                transcribing(progress)
            case .writing:
                writing
            case .failed(let message):
                failed(message)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, Theme.Space.screen)
        .padding(.bottom, Theme.Space.l)
        .screenBackground()
        .onAppear {
            UIApplication.shared.isIdleTimerDisabled = true
            if work == nil { run() }
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
            work?.cancel()
        }
    }

    private var sourceLine: String {
        var parts = [request.source.label]
        if request.duration > 0 { parts.append(TimeText.short(request.duration)) }
        if let pdf = request.pdf { parts.append("\(pdf.pageCount) pages") }
        return parts.joined(separator: " · ")
    }

    // MARK: Stages

    private func transcribing(_ progress: Double) -> some View {
        VStack(alignment: .leading, spacing: Theme.Space.l) {
            MetaLabel("Step 1 of 2 · transcript")
            MetricText(value: "\(Int((progress * 100).rounded()))", unit: "% transcribed", size: 80)
            ProgressBar(value: progress, onHero: false)
            Text("Turning speech into text with Apple speech recognition. Keep Backrow open; an hour of audio takes a few minutes.")
                .font(.smallText)
                .foregroundStyle(Theme.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var writing: some View {
        VStack(alignment: .leading, spacing: Theme.Space.l) {
            MetaLabel(isAudio ? "Step 2 of 2 · writing" : "Writing")
            Text(request.title.isEmpty ? "Writing your notes" : request.title)
                .font(.readingTitle)
                .foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
            if let transcript {
                MetaLabel("\(wordCount(transcript)) words heard", color: Theme.inkTertiary)
            }
            TimelineView(.periodic(from: .now, by: 1)) { context in
                let seconds = context.date.timeIntervalSince(startedWriting)
                VStack(alignment: .leading, spacing: 14) {
                    StageLine(title: "Notes and key terms", done: false, active: true)
                    StageLine(title: "Mind map", done: false, active: true)
                    StageLine(title: "Flashcards and quiz", done: false, active: true)
                    Rectangle().fill(Theme.hairline).frame(height: 1)
                    MetaLabel("Elapsed \(TimeText.clock(seconds))")
                }
                .cardStyle()
            }
            if usedSampleTranscript {
                Text("Demo mode: speech recognition isn't available here, so the sample lecture is used.")
                    .font(.fineText)
                    .foregroundStyle(Theme.inkSecondary)
            }
        }
    }

    private func failed(_ message: String) -> some View {
        VStack(alignment: .leading, spacing: Theme.Space.l) {
            MetaLabel("Didn't finish")
            Text(message)
                .font(.bodyText)
                .foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
            Button("Try again") { run() }
                .buttonStyle(PrimaryButtonStyle(icon: "arrow.clockwise"))
            if let file = request.audioFile {
                ShareLink(item: Library.audioDirectory.appendingPathComponent(file)) {
                    Text("Save the recording")
                }
                .buttonStyle(SecondaryButtonStyle())
            }
            Button("Close") { cancel() }
                .font(.smallText)
                .foregroundStyle(Theme.inkSecondary)
                .frame(maxWidth: .infinity)
        }
    }

    // MARK: Work

    private func run() {
        work?.cancel()
        work = Task { await process() }
    }

    @MainActor
    private func process() async {
        // 1. Get the text: transcript for audio, pasted text, or the PDF's text layer.
        var text = request.text
        if let pdf = request.pdf { text = pdf.text }
        if isAudio {
            if let transcript {
                text = transcript
            } else if let file = request.audioFile {
                stage = .transcribing(0)
                do {
                    let url = Library.audioDirectory.appendingPathComponent(file)
                    let result = try await Transcriber.transcribe(fileURL: url) { value in
                        Task { @MainActor in
                            if case .transcribing = stage { stage = .transcribing(value) }
                        }
                    }
                    transcript = result
                    text = result
                } catch is CancellationError {
                    return
                } catch {
                    if APIClient.shared.isDemoMode {
                        transcript = DemoContent.sampleTranscript
                        usedSampleTranscript = true
                        text = DemoContent.sampleTranscript
                    } else {
                        stage = .failed(error.localizedDescription)
                        return
                    }
                }
            }
        }

        // 2. Write the pack.
        stage = .writing
        startedWriting = Date()
        do {
            let payload = try await APIClient.shared.makePack(
                source: request.source, text: text, pdf: request.pdf?.data, title: request.title,
                level: app.level, userID: app.userID)
            if Task.isCancelled { return }
            let pack = SavedPack(id: UUID(), createdAt: Date(), source: request.source, duration: request.duration,
                                 pageCount: request.pdf?.pageCount ?? 0, sourceText: text,
                                 audioFile: request.audioFile, payload: payload)
            library.add(pack, countsAsFree: !purchases.isPro)
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            app.activeRequest = nil
            try? await Task.sleep(nanoseconds: 450_000_000)
            app.openPackID = pack.id
        } catch is CancellationError {
            return
        } catch {
            if Task.isCancelled { return }
            stage = .failed(error.localizedDescription)
        }
    }

    private func cancel() {
        work?.cancel()
        app.activeRequest = nil
    }

    private func wordCount(_ text: String) -> String {
        let count = text.split(whereSeparator: { $0.isWhitespace }).count
        return count.formatted()
    }
}

private struct StageLine: View {
    let title: String
    let done: Bool
    let active: Bool

    var body: some View {
        HStack(spacing: Theme.Space.m) {
            if done {
                Image(systemName: "checkmark")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Theme.ok)
                    .frame(width: 16)
            } else {
                ProgressView()
                    .controlSize(.small)
                    .frame(width: 16)
            }
            Text(title)
                .font(.bodyText)
                .foregroundStyle(active ? Theme.ink : Theme.inkTertiary)
        }
    }
}
