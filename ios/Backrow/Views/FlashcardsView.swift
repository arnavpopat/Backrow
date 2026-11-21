import SwiftUI

/// Flashcard practice: cards not yet known come first. Tap to flip, then "Again" or "Got it".
struct FlashcardsView: View {
    let packID: UUID

    @EnvironmentObject private var library: Library
    @Environment(\.dismiss) private var dismiss

    @State private var queue: [Int] = []
    @State private var position = 0
    @State private var flipped = false
    @State private var gotCount = 0
    @State private var againCount = 0
    @State private var started = false

    var body: some View {
        VStack(spacing: Theme.Space.l) {
            header

            if let pack = library.pack(id: packID) {
                if position < queue.count {
                    let index = queue[position]
                    let card = pack.payload.flashcards[index]
                    Spacer(minLength: 0)
                    CardFace(text: flipped ? card.back : card.front,
                             label: flipped ? "Answer" : "Card \(position + 1)",
                             isBack: flipped)
                        .rotation3DEffect(.degrees(flipped ? 180 : 0), axis: (x: 0, y: 1, z: 0))
                        .scaleEffect(x: flipped ? -1 : 1, y: 1)
                        .onTapGesture { withAnimation(.easeInOut(duration: 0.3)) { flipped.toggle() } }
                        .accessibilityAddTraits(.isButton)
                        .accessibilityHint("Flips the card")
                    Spacer(minLength: 0)
                    controls(index: index)
                } else {
                    finished(pack)
                }
            }
        }
        .padding(.horizontal, Theme.Space.screen)
        .padding(.bottom, Theme.Space.l)
        .screenBackground()
        .onAppear(perform: startDeck)
    }

    private var header: some View {
        VStack(spacing: Theme.Space.m) {
            HStack {
                Button { dismiss() } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Theme.ink)
                        .frame(width: 32, height: 32)
                        .overlay(Circle().strokeBorder(Theme.hairline, lineWidth: 1))
                }
                .accessibilityLabel("Close")
                Spacer()
                MetaLabel(queue.isEmpty ? "Flashcards" : "\(min(position + 1, queue.count)) / \(queue.count)")
            }
            ProgressBar(value: queue.isEmpty ? 0 : Double(position) / Double(queue.count), onHero: false)
        }
        .padding(.top, Theme.Space.l)
    }

    private func controls(index: Int) -> some View {
        Group {
            if flipped {
                HStack(spacing: 10) {
                    Button("Again") { answer(index: index, known: false) }
                        .buttonStyle(SecondaryButtonStyle())
                    Button("Got it") { answer(index: index, known: true) }
                        .buttonStyle(PrimaryButtonStyle())
                }
            } else {
                Button("Show answer") { withAnimation(.easeInOut(duration: 0.3)) { flipped = true } }
                    .buttonStyle(PrimaryButtonStyle(icon: "arrow.left.arrow.right", status: "Tap the card"))
            }
        }
    }

    private func finished(_ pack: SavedPack) -> some View {
        VStack(alignment: .leading, spacing: Theme.Space.l) {
            Spacer(minLength: 0)
            MetaLabel("Round done")
            MetricText(value: "\(pack.mastery)", unit: "% mastered", size: 72)
            Text(againCount == 0 ? "You knew every card this round." : "\(gotCount) known, \(againCount) to go over again.")
                .font(.bodyText)
                .foregroundStyle(Theme.inkSecondary)
            Spacer(minLength: 0)
            if againCount > 0 {
                Button("Go over the \(againCount) again") { setUp(onlyUnknown: true) }
                    .buttonStyle(PrimaryButtonStyle(icon: "arrow.clockwise"))
            }
            Button("Done") { dismiss() }
                .buttonStyle(SecondaryButtonStyle())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func startDeck() {
        guard !started else { return }
        started = true
        setUp(onlyUnknown: false)
    }

    /// Unknown cards first, then known ones (skipped on a review round).
    private func setUp(onlyUnknown: Bool) {
        guard let pack = library.pack(id: packID) else { return }
        let all = Array(pack.payload.flashcards.indices)
        let unknown = all.filter { !pack.known.contains($0) }.shuffled()
        let known = all.filter { pack.known.contains($0) }.shuffled()
        queue = onlyUnknown ? unknown : unknown + known
        if queue.isEmpty { queue = all.shuffled() }
        position = 0
        flipped = false
        gotCount = 0
        againCount = 0
    }

    private func answer(index: Int, known: Bool) {
        library.mark(card: index, known: known, in: packID)
        if known { gotCount += 1 } else { againCount += 1 }
        flipped = false
        withAnimation(.easeOut(duration: 0.2)) { position += 1 }
    }
}

private struct CardFace: View {
    let text: String
    let label: String
    let isBack: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.l) {
            HStack {
                MetaLabel(label, color: isBack ? Theme.onHeroSecondary : Theme.inkSecondary)
                Spacer()
                Image(systemName: "arrow.left.arrow.right")
                    .font(.system(size: 12, weight: .light))
                    .foregroundStyle(isBack ? Theme.onHeroTertiary : Theme.inkTertiary)
            }
            Spacer(minLength: 0)
            Text(text)
                .font(text.count < 60 ? Font.readingTitle : Font.readingText)
                .foregroundStyle(isBack ? Theme.onHero : Theme.ink)
                .minimumScaleFactor(0.6)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(Theme.Space.xxl)
        .frame(maxWidth: .infinity, minHeight: 360, maxHeight: 460, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                .fill(isBack ? Theme.hero : Theme.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                .strokeBorder(isBack ? Color.clear : Theme.hairline, lineWidth: 1)
        )
        .contentShape(RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
    }
}
