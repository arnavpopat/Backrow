import SwiftUI

/// Multiple-choice practice quiz: answer, see why, next. The best score is kept on the pack.
struct QuizView: View {
    let packID: UUID

    @EnvironmentObject private var library: Library
    @Environment(\.dismiss) private var dismiss

    @State private var position = 0
    @State private var chosen: Int?
    @State private var score = 0
    @State private var recorded = false
    @State private var order: [Int] = []

    var body: some View {
        VStack(spacing: Theme.Space.l) {
            if let pack = library.pack(id: packID) {
                let quiz = pack.payload.quiz
                header(total: quiz.count)
                if position < order.count, order[position] < quiz.count {
                    question(quiz[order[position]])
                } else if !order.isEmpty {
                    finished(pack, total: quiz.count)
                }
            }
        }
        .padding(.horizontal, Theme.Space.screen)
        .padding(.bottom, Theme.Space.l)
        .screenBackground()
        .onAppear {
            if order.isEmpty, let pack = library.pack(id: packID) {
                order = Array(pack.payload.quiz.indices)
            }
        }
    }

    private func header(total: Int) -> some View {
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
                MetaLabel("Score \(score) · \(min(position + 1, total)) / \(total)")
            }
            ProgressBar(value: total == 0 ? 0 : Double(position) / Double(total), onHero: false)
        }
        .padding(.top, Theme.Space.l)
    }

    private func question(_ item: PackPayload.QuizQuestion) -> some View {
        VStack(alignment: .leading, spacing: Theme.Space.l) {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Space.l) {
                    Text(item.question)
                        .font(.heroTitle)
                        .foregroundStyle(Theme.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, Theme.Space.s)

                    VStack(spacing: 10) {
                        ForEach(Array(item.options.enumerated()), id: \.offset) { index, option in
                            OptionRow(letter: String(Array("ABCDE")[min(index, 4)]),
                                      text: option,
                                      state: state(for: index, answer: item.answerIndex)) {
                                choose(index, answer: item.answerIndex)
                            }
                            .disabled(chosen != nil)
                        }
                    }

                    if let chosen {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(spacing: 8) {
                                StatusDot(color: chosen == item.answerIndex ? Theme.ok : Theme.danger)
                                MetaLabel(chosen == item.answerIndex ? "Correct" : "Not quite")
                            }
                            Text(item.explanation)
                                .font(.smallText)
                                .foregroundStyle(Theme.ink)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(Theme.Space.l)
                        .background(RoundedRectangle(cornerRadius: Theme.Radius.inner, style: .continuous).fill(Theme.sunken))
                    }
                }
            }
            if chosen != nil {
                Button(position + 1 < order.count ? "Next question" : "See score") {
                    chosen = nil
                    withAnimation(.easeOut(duration: 0.2)) { position += 1 }
                }
                .buttonStyle(PrimaryButtonStyle(icon: "arrow.right"))
            }
        }
    }

    private func state(for index: Int, answer: Int) -> OptionRow.Look {
        guard let chosen else { return .idle }
        if index == answer { return .correct }
        if index == chosen { return .wrong }
        return .dimmed
    }

    private func choose(_ index: Int, answer: Int) {
        guard chosen == nil else { return }
        withAnimation(.easeOut(duration: 0.2)) { chosen = index }
        if index == answer { score += 1 }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    private func finished(_ pack: SavedPack, total: Int) -> some View {
        VStack(alignment: .leading, spacing: Theme.Space.l) {
            Spacer(minLength: 0)
            MetaLabel("Quiz done")
            MetricText(value: "\(score)", unit: "of \(total)", size: 88)
            Text(verdict(total: total))
                .font(.bodyText)
                .foregroundStyle(Theme.inkSecondary)
            if let best = pack.bestQuizScore, recorded {
                MetaLabel("Best \(best) / \(total)")
            }
            Spacer(minLength: 0)
            Button("Retake quiz") {
                order = Array(pack.payload.quiz.indices).shuffled()
                position = 0
                score = 0
                chosen = nil
                recorded = false
            }
            .buttonStyle(PrimaryButtonStyle(icon: "arrow.clockwise"))
            Button("Done") { dismiss() }
                .buttonStyle(SecondaryButtonStyle())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onAppear {
            guard !recorded else { return }
            recorded = true
            library.recordQuiz(score: score, in: packID)
        }
    }

    private func verdict(total: Int) -> String {
        guard total > 0 else { return "" }
        let share = Double(score) / Double(total)
        if share == 1 { return "Every answer right. You're ready for this one." }
        if share >= 0.7 { return "Solid. Go over the cards you missed and try again." }
        return "Worth another pass. Run the flashcards first, then retake it."
    }
}

private struct OptionRow: View {
    enum Look { case idle, correct, wrong, dimmed }

    let letter: String
    let text: String
    let state: Look
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(alignment: .firstTextBaseline, spacing: 14) {
                Text(letter)
                    .font(.geistMono(13, medium: true))
                    .foregroundStyle(letterColor)
                    .frame(width: 16)
                Text(text)
                    .font(.bodyText)
                    .foregroundStyle(state == .dimmed ? Theme.inkTertiary : Theme.ink)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                if state == .correct {
                    Image(systemName: "checkmark").font(.system(size: 13, weight: .medium)).foregroundStyle(Theme.ok)
                } else if state == .wrong {
                    Image(systemName: "xmark").font(.system(size: 13, weight: .medium)).foregroundStyle(Theme.danger)
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: Theme.Radius.inner, style: .continuous).fill(Theme.surface))
            .overlay(RoundedRectangle(cornerRadius: Theme.Radius.inner, style: .continuous)
                .strokeBorder(border, lineWidth: state == .idle || state == .dimmed ? 1 : 1.5))
            .contentShape(RoundedRectangle(cornerRadius: Theme.Radius.inner, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private var letterColor: Color {
        switch state {
        case .correct: return Theme.ok
        case .wrong: return Theme.danger
        default: return Theme.inkTertiary
        }
    }

    private var border: Color {
        switch state {
        case .correct: return Theme.ok
        case .wrong: return Theme.danger
        default: return Theme.hairline
        }
    }
}
