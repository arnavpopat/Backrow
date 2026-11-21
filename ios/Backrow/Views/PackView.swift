import SwiftUI

/// One pack: Notes, Map, Cards, Quiz and Ask, switched with a pill selector under the title.
struct PackView: View {
    let packID: UUID

    @EnvironmentObject private var app: AppState
    @EnvironmentObject private var library: Library
    @EnvironmentObject private var purchases: PurchaseManager
    @Environment(\.dismiss) private var dismiss

    enum Part: String, CaseIterable, Identifiable {
        case notes = "Notes", map = "Map", cards = "Cards", quiz = "Quiz", ask = "Ask"
        var id: String { rawValue }
    }

    @State private var part: Part = .notes
    @State private var showFlashcards = false
    @State private var showQuiz = false
    @State private var showTranscript = false
    @State private var confirmDelete = false

    var body: some View {
        Group {
            if let pack = library.pack(id: packID) {
                VStack(spacing: 0) {
                    header(pack)
                    PartPicker(selection: $part)
                        .padding(.horizontal, Theme.Space.screen)
                        .padding(.bottom, Theme.Space.m)
                    Rectangle().fill(Theme.hairline).frame(height: 1)
                    content(pack)
                }
                .fullScreenCover(isPresented: $showFlashcards) {
                    FlashcardsView(packID: packID).environmentObject(library)
                }
                .fullScreenCover(isPresented: $showQuiz) {
                    QuizView(packID: packID).environmentObject(library)
                }
                .sheet(isPresented: $showTranscript) {
                    TranscriptView(pack: pack)
                }
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) { menu(pack) }
                }
            } else {
                Text("This pack was deleted.")
                    .font(.bodyText)
                    .foregroundStyle(Theme.inkSecondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .screenBackground()
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .confirmationDialog("Delete this pack?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete pack and recording", role: .destructive) {
                library.delete(id: packID)
                dismiss()
            }
        }
        .onAppear {
            app.isTabBarHidden = true
            library.touch(packID)
        }
        .onDisappear { app.isTabBarHidden = false }
    }

    private func header(_ pack: SavedPack) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            MetaLabel("\(pack.payload.course) · \(pack.metaLine)")
                .lineLimit(1)
            Text(pack.title)
                .font(.screenTitle)
                .foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, Theme.Space.screen)
        .padding(.top, Theme.Space.xs)
        .padding(.bottom, Theme.Space.l)
    }

    @ViewBuilder
    private func content(_ pack: SavedPack) -> some View {
        switch part {
        case .notes:
            ScrollView { NotesView(pack: pack, showTranscript: { showTranscript = true }).padding(Theme.Space.screen) }
        case .map:
            ScrollView { MindMapView(map: pack.payload.mindMap).padding(Theme.Space.screen) }
        case .cards:
            ScrollView { cardsSummary(pack).padding(Theme.Space.screen) }
        case .quiz:
            ScrollView { quizSummary(pack).padding(Theme.Space.screen) }
        case .ask:
            AskView(packID: packID)
        }
    }

    private func menu(_ pack: SavedPack) -> some View {
        Menu {
            ShareLink(item: pack.payload.plainText, subject: Text(pack.title)) {
                Label("Share notes", systemImage: "square.and.arrow.up")
            }
            if !pack.sourceText.isEmpty || pack.audioFile != nil {
                Button { showTranscript = true } label: {
                    Label(pack.source == .pdf ? "Source text" : "Transcript", systemImage: "text.quote")
                }
            }
            Button(role: .destructive) { confirmDelete = true } label: {
                Label("Delete", systemImage: "trash")
            }
        } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Theme.ink)
                .frame(width: 32, height: 32)
                .overlay(Circle().strokeBorder(Theme.hairline, lineWidth: 1))
        }
        .accessibilityLabel("More")
    }

    // MARK: Cards and quiz summaries

    private func cardsSummary(_ pack: SavedPack) -> some View {
        VStack(alignment: .leading, spacing: Theme.Space.l) {
            VStack(alignment: .leading, spacing: Theme.Space.l) {
                MetaLabel("\(pack.payload.flashcards.count) cards · \(pack.known.count) known", color: Theme.onHeroSecondary)
                MetricText(value: "\(pack.mastery)", unit: "% known", size: 72, color: Theme.onHero, unitColor: Theme.onHeroSecondary)
                ProgressBar(value: Double(pack.mastery) / 100)
                Button("Study flashcards") { showFlashcards = true }
                    .buttonStyle(PrimaryButtonStyle(icon: "rectangle.on.rectangle", status: "Unknown first", inverted: true))
            }
            .heroCardStyle()

            CardTitle("In this deck")
            VStack(spacing: 0) {
                ForEach(Array(pack.payload.flashcards.enumerated()), id: \.offset) { index, card in
                    HStack(alignment: .firstTextBaseline, spacing: Theme.Space.m) {
                        StatusDot(color: pack.known.contains(index) ? Theme.ok : Theme.hairline)
                        Text(card.front)
                            .font(.smallText)
                            .foregroundStyle(Theme.ink)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(.vertical, 12)
                    if index < pack.payload.flashcards.count - 1 {
                        Rectangle().fill(Theme.hairline).frame(height: 1)
                    }
                }
            }
            .cardStyle(padding: Theme.Space.l)
        }
    }

    private func quizSummary(_ pack: SavedPack) -> some View {
        let total = pack.payload.quiz.count
        return VStack(alignment: .leading, spacing: Theme.Space.l) {
            VStack(alignment: .leading, spacing: Theme.Space.l) {
                MetaLabel("\(total) questions · multiple choice", color: Theme.onHeroSecondary)
                if let best = pack.bestQuizScore {
                    MetricText(value: "\(best)", unit: "of \(total) best", size: 72, color: Theme.onHero, unitColor: Theme.onHeroSecondary)
                } else {
                    MetricText(value: "–", unit: "not taken yet", size: 72, color: Theme.onHero, unitColor: Theme.onHeroSecondary)
                }
                Button(pack.bestQuizScore == nil ? "Take the quiz" : "Retake the quiz") { showQuiz = true }
                    .buttonStyle(PrimaryButtonStyle(icon: "checkmark", status: "\(total) Qs", inverted: true))
            }
            .heroCardStyle()
            Text("Questions are written from this lecture only, with the reason for each answer.")
                .font(.smallText)
                .foregroundStyle(Theme.inkSecondary)
        }
    }
}

/// Pill selector: the selected part is a dark capsule.
private struct PartPicker: View {
    @Binding var selection: PackView.Part

    var body: some View {
        HStack(spacing: 4) {
            ForEach(PackView.Part.allCases) { part in
                let isSelected = part == selection
                Button {
                    withAnimation(.easeOut(duration: 0.2)) { selection = part }
                } label: {
                    Text(part.rawValue)
                        .font(.smallStrong)
                        .foregroundStyle(isSelected ? Theme.onHero : Theme.inkSecondary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 36)
                        .background(Capsule().fill(isSelected ? Theme.ink : Color.clear))
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(4)
        .background(Capsule().fill(Theme.surface))
        .overlay(Capsule().strokeBorder(Theme.hairline, lineWidth: 1))
    }
}

// MARK: - Notes

struct NotesView: View {
    let pack: SavedPack
    let showTranscript: () -> Void

    var body: some View {
        let payload = pack.payload
        VStack(alignment: .leading, spacing: Theme.Space.xl) {
            if payload.sample == true {
                MetaLabel("Sample pack", color: Theme.accent)
            }

            VStack(alignment: .leading, spacing: Theme.Space.m) {
                CardTitle("Summary")
                ForEach(payload.summary, id: \.self) { line in
                    Text(line)
                        .font(.bodyText)
                        .foregroundStyle(Theme.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .cardStyle()

            if !payload.flagged.isEmpty {
                VStack(alignment: .leading, spacing: Theme.Space.m) {
                    MetaLabel(pack.source == .pdf ? "Flagged in the document" : "Flagged in class", color: Theme.onHeroSecondary)
                    ForEach(payload.flagged, id: \.self) { line in
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            RoundedRectangle(cornerRadius: 2, style: .continuous)
                                .fill(Theme.accent)
                                .frame(width: 6, height: 6)
                            Text(line)
                                .font(.smallText)
                                .foregroundStyle(Theme.onHero)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .heroCardStyle()
            }

            ForEach(Array(payload.sections.enumerated()), id: \.offset) { index, section in
                VStack(alignment: .leading, spacing: Theme.Space.m) {
                    MetaLabel(String(format: "%02d", index + 1), color: Theme.inkTertiary)
                    Text(section.heading)
                        .font(.heroTitle)
                        .foregroundStyle(Theme.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(section.points, id: \.self) { point in
                            HStack(alignment: .firstTextBaseline, spacing: 10) {
                                Circle().fill(Theme.inkTertiary).frame(width: 4, height: 4)
                                    .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + 5 }
                                Text(point)
                                    .font(.bodyText)
                                    .foregroundStyle(Theme.ink)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                    if !section.example.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            MetaLabel("Example")
                            Text(section.example)
                                .font(.smallText)
                                .foregroundStyle(Theme.ink)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(Theme.Space.l)
                        .background(RoundedRectangle(cornerRadius: Theme.Radius.inner, style: .continuous).fill(Theme.sunken))
                    }
                }
                .textSelection(.enabled)
            }

            if !payload.keyTerms.isEmpty {
                VStack(alignment: .leading, spacing: Theme.Space.m) {
                    CardTitle("Key terms")
                    ForEach(Array(payload.keyTerms.enumerated()), id: \.offset) { index, term in
                        VStack(alignment: .leading, spacing: 3) {
                            Text(term.term).font(.bodyStrong).foregroundStyle(Theme.ink)
                            Text(term.definition).font(.smallText).foregroundStyle(Theme.inkSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        if index < payload.keyTerms.count - 1 {
                            Rectangle().fill(Theme.hairline).frame(height: 1)
                        }
                    }
                }
                .cardStyle()
            }

            if !pack.sourceText.isEmpty {
                Button(action: showTranscript) {
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(pack.source == .pdf ? "Source text" : "Full transcript")
                                .font(.bodyStrong).foregroundStyle(Theme.ink)
                            MetaLabel("\(pack.sourceText.split(whereSeparator: { $0.isWhitespace }).count.formatted()) words")
                        }
                        Spacer()
                        ArrowBadge()
                    }
                    .cardStyle(padding: Theme.Space.l)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.bottom, Theme.Space.xxl)
    }
}

// MARK: - Mind map

/// The mind map as a tree: the topic in a dark card, each main idea a branch with its sub-ideas,
/// joined by thin lines. Reads top to bottom on a phone instead of a canvas you have to pan.
struct MindMapView: View {
    let map: PackPayload.MindMap

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 6) {
                MetaLabel("Topic · \(map.branches.count) ideas", color: Theme.onHeroSecondary)
                Text(map.center)
                    .font(.heroTitle)
                    .foregroundStyle(Theme.onHero)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .heroCardStyle()

            ForEach(Array(map.branches.enumerated()), id: \.offset) { index, branch in
                BranchView(branch: branch, isLast: index == map.branches.count - 1)
            }
        }
        .padding(.bottom, Theme.Space.xxl)
    }
}

private struct BranchView: View {
    let branch: PackPayload.MindMap.Branch
    let isLast: Bool

    /// Where the trunk runs (x) and where the elbow meets this branch's card (y).
    private let trunkX: CGFloat = 22
    private let elbowY: CGFloat = 40

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(Theme.accent)
                        .frame(width: 8, height: 8)
                    Text(branch.label)
                        .font(.cardTitle)
                        .foregroundStyle(Theme.ink)
                }
                FlowLayout(spacing: 6) {
                    ForEach(branch.children, id: \.self) { child in
                        Text(child)
                            .font(.fineText)
                            .foregroundStyle(Theme.ink)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(Capsule().fill(Theme.sunken))
                    }
                }
            }
        .padding(Theme.Space.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: Theme.Radius.inner, style: .continuous).fill(Theme.surface))
        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.inner, style: .continuous).strokeBorder(Theme.hairline, lineWidth: 1))
        .padding(.top, 14)
        .padding(.leading, 40)
        // The trunk line down the left, with an elbow into this branch.
        .background(alignment: .topLeading) {
            GeometryReader { geo in
                Path { path in
                    path.move(to: CGPoint(x: trunkX, y: 0))
                    path.addLine(to: CGPoint(x: trunkX, y: isLast ? elbowY : geo.size.height))
                    path.move(to: CGPoint(x: trunkX, y: elbowY))
                    path.addLine(to: CGPoint(x: 40, y: elbowY))
                }
                .stroke(Theme.inkTertiary.opacity(0.5), lineWidth: 1)
            }
        }
    }
}

/// Wraps chips onto as many lines as they need.
struct FlowLayout: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0, widest: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > 0 && x + size.width > width {
                y += rowHeight + spacing
                x = 0
                rowHeight = 0
            }
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
            widest = max(widest, x - spacing)
        }
        return CGSize(width: min(widest, width), height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, rowHeight: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > bounds.minX && x + size.width > bounds.maxX {
                y += rowHeight + spacing
                x = bounds.minX
                rowHeight = 0
            }
            view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}
