import SwiftUI

/// Ask the lecture: questions answered from this pack's transcript or source text.
struct AskView: View {
    let packID: UUID

    @EnvironmentObject private var app: AppState
    @EnvironmentObject private var library: Library
    @EnvironmentObject private var purchases: PurchaseManager

    @State private var draft = ""
    @State private var isAsking = false
    @State private var errorMessage: String?
    @FocusState private var focused: Bool

    private let suggestions = [
        "Explain the hardest part simply",
        "What's most likely on the exam?",
        "Quiz me on this lecture",
    ]

    var body: some View {
        if let pack = library.pack(id: packID) {
            VStack(spacing: 0) {
                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(alignment: .leading, spacing: Theme.Space.m) {
                            if pack.conversation.isEmpty {
                                intro(pack)
                            } else {
                                HStack {
                                    MetaLabel("\(pack.conversation.filter(\.fromStudent).count) questions")
                                    Spacer()
                                    Button("Clear") { library.clearConversation(in: packID) }
                                        .font(.fineText)
                                        .foregroundStyle(Theme.inkSecondary)
                                }
                                ForEach(pack.conversation) { turn in
                                    TurnView(turn: turn).id(turn.id)
                                }
                            }
                            if isAsking {
                                HStack(spacing: 10) {
                                    ProgressView().controlSize(.small)
                                    MetaLabel("Reading the lecture")
                                }
                                .padding(.vertical, Theme.Space.s)
                                .id("thinking")
                            }
                            if let errorMessage {
                                Text(errorMessage)
                                    .font(.smallText)
                                    .foregroundStyle(Theme.danger)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .padding(Theme.Space.screen)
                    }
                    .scrollDismissesKeyboard(.interactively)
                    .onChange(of: pack.conversation.count) { _, _ in
                        if let last = pack.conversation.last {
                            withAnimation { proxy.scrollTo(last.id, anchor: .bottom) }
                        }
                    }
                    .onChange(of: isAsking) { _, asking in
                        if asking { withAnimation { proxy.scrollTo("thinking", anchor: .bottom) } }
                    }
                }
                inputBar(pack)
            }
        }
    }

    private func intro(_ pack: SavedPack) -> some View {
        VStack(alignment: .leading, spacing: Theme.Space.l) {
            VStack(alignment: .leading, spacing: 6) {
                CardTitle("Ask this lecture")
                Text("Answers come from what was actually said in \(pack.source == .pdf ? "the document" : "class"), and say so when it wasn't covered.")
                    .font(.smallText)
                    .foregroundStyle(Theme.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            VStack(spacing: 8) {
                ForEach(suggestions, id: \.self) { suggestion in
                    Button { send(suggestion, in: pack) } label: {
                        HStack {
                            Text(suggestion).font(.smallText).foregroundStyle(Theme.ink)
                            Spacer()
                            Image(systemName: "arrow.up.right").font(.system(size: 11)).foregroundStyle(Theme.inkTertiary)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 14)
                        .background(RoundedRectangle(cornerRadius: Theme.Radius.small, style: .continuous).fill(Theme.surface))
                        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.small, style: .continuous).strokeBorder(Theme.hairline, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .disabled(isAsking)
                }
            }
            if !purchases.isPro {
                MetaLabel("\(library.freeQuestionsLeft) free questions left", color: Theme.inkTertiary)
            }
        }
    }

    private func inputBar(_ pack: SavedPack) -> some View {
        HStack(spacing: 10) {
            TextField("Ask about this lecture", text: $draft, axis: .vertical)
                .font(.bodyText)
                .lineLimit(1...4)
                .focused($focused)
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Theme.surface))
                .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Theme.hairline, lineWidth: 1))
            Button { send(draft, in: pack) } label: {
                Image(systemName: "arrow.up")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Color.white)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(canSend ? Theme.accent : Theme.inkTertiary))
            }
            .disabled(!canSend)
            .accessibilityLabel("Send")
        }
        .padding(.horizontal, Theme.Space.screen)
        .padding(.vertical, 10)
        .background(Theme.paper)
        .overlay(alignment: .top) { Rectangle().fill(Theme.hairline).frame(height: 1) }
    }

    private var canSend: Bool {
        !isAsking && draft.trimmingCharacters(in: .whitespacesAndNewlines).count >= 2
    }

    private func send(_ text: String, in pack: SavedPack) {
        let question = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard question.count >= 2, !isAsking else { return }
        if !purchases.isPro && library.freeQuestionsLeft == 0 {
            app.isPaywallPresented = true
            return
        }
        errorMessage = nil
        draft = ""
        focused = false
        // Ask about the pack as it was before this question, so the history doesn't repeat it.
        let before = pack
        library.append(AskTurn(fromStudent: true, text: question), in: packID)
        isAsking = true
        Task {
            defer { isAsking = false }
            do {
                let answer = try await APIClient.shared.ask(pack: before, question: question, userID: app.userID)
                library.append(AskTurn(fromStudent: false, text: answer.answer, inMaterial: answer.inMaterial), in: packID)
                if !purchases.isPro { library.countFreeQuestion() }
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}

private struct TurnView: View {
    let turn: AskTurn

    var body: some View {
        if turn.fromStudent {
            HStack {
                Spacer(minLength: 48)
                Text(turn.text)
                    .font(.bodyText)
                    .foregroundStyle(Theme.onHero)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .background(RoundedRectangle(cornerRadius: Theme.Radius.inner, style: .continuous).fill(Theme.ink))
            }
        } else {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    StatusDot(color: turn.inMaterial ? Theme.ok : Theme.inkTertiary)
                    MetaLabel(turn.inMaterial ? "From the lecture" : "Not covered · general answer")
                }
                Text(turn.text)
                    .font(.bodyText)
                    .foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .cardStyle(padding: Theme.Space.l)
        }
    }
}
