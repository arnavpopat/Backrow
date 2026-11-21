import SwiftUI

/// The recorder: a dark screen with a big light timer, the level meter, and pause / finish.
struct RecordView: View {
    @EnvironmentObject private var app: AppState
    @StateObject private var recorder = Recorder()

    @State private var title = ""
    @State private var confirmDiscard = false
    @State private var confirmShort = false
    @FocusState private var titleFocused: Bool

    var body: some View {
        ZStack {
            Theme.hero.ignoresSafeArea()
            DotGrid(color: Theme.onHero.opacity(0.06)).ignoresSafeArea()

            VStack(alignment: .leading, spacing: Theme.Space.xl) {
                header
                Spacer(minLength: 0)

                VStack(alignment: .leading, spacing: Theme.Space.s) {
                    MetaLabel(statusText, color: Theme.onHeroSecondary)
                    Text(TimeText.clock(recorder.elapsed))
                        .font(.metric(80))
                        .tracking(-2.4)
                        .monospacedDigit()
                        .foregroundStyle(Theme.onHero)
                        .contentTransition(.numericText())
                        .accessibilityLabel("Recorded \(TimeText.short(recorder.elapsed))")
                }

                LevelBars(levels: recorder.levels)
                    .frame(height: 64)
                    .opacity(recorder.state == .recording ? 1 : 0.35)

                TextField("", text: $title, prompt: Text("Lecture title, optional").foregroundColor(Theme.onHeroTertiary))
                    .font(.bodyText)
                    .foregroundStyle(Theme.onHero)
                    .focused($titleFocused)
                    .submitLabel(.done)
                    .padding(.vertical, 14)
                    .overlay(alignment: .bottom) { Rectangle().fill(Theme.onHeroLine).frame(height: 1) }

                Text("Lock the screen if you like; recording carries on. A phone call pauses it.")
                    .font(.fineText)
                    .foregroundStyle(Theme.onHeroTertiary)
                    .fixedSize(horizontal: false, vertical: true)

                if let message = recorder.errorMessage {
                    Text(message)
                        .font(.smallText)
                        .foregroundStyle(Theme.onHero)
                        .padding(Theme.Space.l)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: Theme.Radius.inner, style: .continuous).fill(Theme.onHeroLine))
                }

                Spacer(minLength: 0)
                controls
            }
            .padding(.horizontal, Theme.Space.screen)
            .padding(.bottom, Theme.Space.l)
        }
        .preferredColorScheme(.dark)
        .task { await recorder.start() }
        .confirmationDialog("Discard this recording?", isPresented: $confirmDiscard, titleVisibility: .visible) {
            Button("Discard recording", role: .destructive) {
                recorder.discard()
                app.isRecording = false
            }
            Button("Keep recording", role: .cancel) {}
        }
        .alert("That's very short", isPresented: $confirmShort) {
            Button("Keep recording", role: .cancel) {}
            Button("Make notes anyway") { finish(force: true) }
        } message: {
            Text("Under a minute of audio rarely makes useful notes.")
        }
    }

    private var statusText: String {
        switch recorder.state {
        case .idle: return "Starting"
        case .recording: return "Recording · live"
        case .paused: return "Paused"
        case .finished: return "Saved"
        }
    }

    private var header: some View {
        HStack {
            Button {
                if recorder.elapsed < 3 {
                    recorder.discard()
                    app.isRecording = false
                } else {
                    confirmDiscard = true
                }
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Theme.onHero)
                    .frame(width: 32, height: 32)
                    .overlay(Circle().strokeBorder(Theme.onHeroLine, lineWidth: 1))
            }
            .accessibilityLabel("Discard")
            Spacer()
            HStack(spacing: 6) {
                StatusDot(color: recorder.state == .recording ? Theme.accent : Theme.onHeroTertiary)
                MetaLabel(MetaDate.today, color: Theme.onHeroSecondary)
            }
        }
        .padding(.top, Theme.Space.l)
    }

    private var controls: some View {
        VStack(spacing: 10) {
            Button("Finish and make notes") { finish(force: false) }
                .buttonStyle(PrimaryButtonStyle(icon: "stop.fill", status: TimeText.short(recorder.elapsed), inverted: true))
                .disabled(recorder.state == .idle)
            Button(recorder.state == .paused ? "Resume" : "Pause") {
                if recorder.state == .paused { recorder.resume() } else { recorder.pause() }
            }
            .buttonStyle(DarkOutlineButtonStyle())
            .disabled(recorder.state == .idle)
        }
    }

    private func finish(force: Bool) {
        if !force && recorder.elapsed < 60 {
            confirmShort = true
            return
        }
        guard let result = recorder.finish() else {
            recorder.errorMessage = "Nothing was recorded. Check the microphone and try again."
            return
        }
        let name = title.trimmingCharacters(in: .whitespacesAndNewlines)
        app.isRecording = false
        // Let the recorder close before the processing screen opens.
        Task {
            try? await Task.sleep(nanoseconds: 500_000_000)
            app.activeRequest = PackRequest(source: .recording, audioFile: result.file, duration: result.duration, title: name)
        }
    }
}

/// Outlined pill for dark screens.
struct DarkOutlineButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.bodyStrong)
            .foregroundStyle(Theme.onHero)
            .frame(maxWidth: .infinity, minHeight: 52)
            .overlay(Capsule().strokeBorder(Theme.onHeroLine, lineWidth: 1))
            .contentShape(Capsule())
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}
