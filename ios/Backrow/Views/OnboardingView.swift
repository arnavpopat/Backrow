import SwiftUI

/// Three short screens: what Backrow does, their level, and the microphone ask.
struct OnboardingView: View {
    @EnvironmentObject private var app: AppState
    @EnvironmentObject private var purchases: PurchaseManager

    @State private var step = 0
    @State private var isAsking = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                MetaLabel("Backrow · \(step + 1) of 3")
                Spacer()
                if step > 0 {
                    Button("Back") { withAnimation(.easeOut(duration: 0.25)) { step -= 1 } }
                        .font(.smallText)
                        .foregroundStyle(Theme.inkSecondary)
                }
            }
            .padding(.top, Theme.Space.l)

            Group {
                switch step {
                case 0: intro
                case 1: levelStep
                default: permissionStep
                }
            }
            .transition(.opacity)
        }
        .padding(.horizontal, Theme.Space.screen)
        .padding(.bottom, Theme.Space.l)
        .screenBackground()
    }

    // MARK: Steps

    private var intro: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xl) {
            Spacer(minLength: Theme.Space.l)
            IntroPreview()
            VStack(alignment: .leading, spacing: Theme.Space.m) {
                Text("Record the lecture.\nStudy the notes.")
                    .font(.geist(34, .medium, relativeTo: .largeTitle))
                    .foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Backrow turns a lecture recording or a PDF into clean notes, a mind map, flashcards and a practice quiz. Then ask it anything about what was said.")
                    .font(.bodyText)
                    .foregroundStyle(Theme.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            Button("Continue") { next() }
                .buttonStyle(PrimaryButtonStyle(icon: "arrow.right"))
        }
    }

    private var levelStep: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xl) {
            VStack(alignment: .leading, spacing: Theme.Space.s) {
                Text("Where are you studying?")
                    .font(.screenTitle)
                    .foregroundStyle(Theme.ink)
                Text("Notes are written for your level. You can change it later in Me.")
                    .font(.smallText)
                    .foregroundStyle(Theme.inkSecondary)
            }
            .padding(.top, Theme.Space.xxl)

            VStack(spacing: 10) {
                ForEach(StudyLevel.allCases) { level in
                    ChoiceRow(title: level.title, detail: level.detail, isSelected: app.level == level) {
                        app.level = level
                    }
                }
            }
            Spacer(minLength: 0)
            Button("Continue") { next() }
                .buttonStyle(PrimaryButtonStyle(icon: "arrow.right"))
        }
    }

    private var permissionStep: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xl) {
            VStack(alignment: .leading, spacing: Theme.Space.s) {
                Text("Two permissions")
                    .font(.screenTitle)
                    .foregroundStyle(Theme.ink)
                Text("Backrow records with the microphone, then turns speech into text with Apple's speech recognition, on your iPhone where it supports that. Backrow's server only ever gets the text, never the recording.")
                    .font(.smallText)
                    .foregroundStyle(Theme.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.top, Theme.Space.xxl)

            VStack(alignment: .leading, spacing: Theme.Space.l) {
                PermissionLine(symbol: "mic", title: "Microphone", detail: "To record lectures, even with the screen locked.")
                Rectangle().fill(Theme.hairline).frame(height: 1)
                PermissionLine(symbol: "waveform", title: "Speech recognition", detail: "To write the transcript, on device where supported.")
            }
            .cardStyle()

            MetaLabel("Ask a lecturer before you record a class")
            Spacer(minLength: 0)
            Button(isAsking ? "Asking" : "Allow and start") {
                Task { await allowAndFinish() }
            }
            .buttonStyle(PrimaryButtonStyle(icon: "mic", status: "2 prompts"))
            .disabled(isAsking)
            Button("Not now") { finish() }
                .buttonStyle(SecondaryButtonStyle())
        }
    }

    // MARK: Actions

    private func next() {
        withAnimation(.easeOut(duration: 0.25)) { step += 1 }
    }

    private func allowAndFinish() async {
        isAsking = true
        _ = await Recorder.requestPermission()
        _ = await Transcriber.requestAuthorization()
        isAsking = false
        finish()
    }

    private func finish() {
        app.hasOnboarded = true
        guard !app.hasSeenIntroPaywall, !purchases.isPro else { return }
        app.hasSeenIntroPaywall = true
        Task {
            try? await Task.sleep(nanoseconds: 600_000_000)
            app.isPaywallPresented = true
        }
    }
}

/// A selectable row with a title and a quiet detail line.
struct ChoiceRow: View {
    let title: String
    let detail: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: Theme.Space.m) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(.bodyStrong).foregroundStyle(Theme.ink)
                    Text(detail).font(.fineText).foregroundStyle(Theme.inkSecondary)
                }
                Spacer()
                Circle()
                    .strokeBorder(isSelected ? Theme.ink : Theme.hairline, lineWidth: isSelected ? 6 : 1.5)
                    .frame(width: 20, height: 20)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 16)
            .background(RoundedRectangle(cornerRadius: Theme.Radius.inner, style: .continuous).fill(Theme.surface))
            .overlay(RoundedRectangle(cornerRadius: Theme.Radius.inner, style: .continuous)
                .strokeBorder(isSelected ? Theme.ink : Theme.hairline, lineWidth: 1))
            .contentShape(RoundedRectangle(cornerRadius: Theme.Radius.inner, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

private struct PermissionLine: View {
    let symbol: String
    let title: String
    let detail: String

    var body: some View {
        HStack(alignment: .top, spacing: Theme.Space.m) {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .light))
                .foregroundStyle(Theme.ink)
                .frame(width: 36, height: 36)
                .overlay(Circle().strokeBorder(Theme.hairline, lineWidth: 1))
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.bodyStrong).foregroundStyle(Theme.ink)
                Text(detail).font(.fineText).foregroundStyle(Theme.inkSecondary)
            }
        }
    }
}

/// The dark hero on the first screen: a recording turning into notes.
private struct IntroPreview: View {
    private let levels: [Float] = (0..<40).map { i in
        let x = Double(i)
        return Float(0.25 + 0.55 * abs(sin(x * 0.55) * cos(x * 0.21)))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.l) {
            HStack {
                HStack(spacing: 6) {
                    StatusDot(color: Theme.accent)
                    MetaLabel("Recording · 48:12", color: Theme.onHeroSecondary)
                }
                Spacer()
                MetaLabel("Econ 101", color: Theme.onHeroTertiary)
            }
            LevelBars(levels: levels)
                .frame(height: 44)
            Rectangle().fill(Theme.onHeroLine).frame(height: 1)
            VStack(alignment: .leading, spacing: 8) {
                MetaLabel("Notes · 6 sections · 12 cards", color: Theme.onHeroTertiary)
                Text("Supply, demand and equilibrium")
                    .font(.heroTitle)
                    .foregroundStyle(Theme.onHero)
                Text("A change in the good's own price is a movement along the curve. Anything else shifts it.")
                    .font(.smallText)
                    .foregroundStyle(Theme.onHeroSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .heroCardStyle()
        .accessibilityHidden(true)
    }
}
