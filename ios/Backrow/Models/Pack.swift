import Foundation

/// What the server sends back for a study pack (see server/lib/pack.ts).
struct PackPayload: Codable, Hashable {
    struct Section: Codable, Hashable {
        let heading: String
        let points: [String]
        let example: String
    }

    struct KeyTerm: Codable, Hashable {
        let term: String
        let definition: String
    }

    struct MindMap: Codable, Hashable {
        struct Branch: Codable, Hashable {
            let label: String
            let children: [String]
        }

        let center: String
        let branches: [Branch]
    }

    struct Flashcard: Codable, Hashable {
        let front: String
        let back: String
    }

    struct QuizQuestion: Codable, Hashable {
        let question: String
        let options: [String]
        let answerIndex: Int
        let explanation: String
    }

    let title: String
    let course: String
    let summary: [String]
    let sections: [Section]
    let keyTerms: [KeyTerm]
    let mindMap: MindMap
    let flagged: [String]
    let flashcards: [Flashcard]
    let quiz: [QuizQuestion]
    var sample: Bool? = nil

    /// The notes as plain text, for sharing and as Ask's context when there's no transcript.
    var plainText: String {
        var lines: [String] = [title, ""]
        lines += summary
        for section in sections {
            lines += ["", section.heading]
            lines += section.points.map { "- \($0)" }
            if !section.example.isEmpty { lines.append("Example: \(section.example)") }
        }
        if !keyTerms.isEmpty {
            lines += ["", "Key terms"]
            lines += keyTerms.map { "- \($0.term): \($0.definition)" }
        }
        if !flagged.isEmpty {
            lines += ["", "Flagged in class"]
            lines += flagged.map { "- \($0)" }
        }
        return lines.joined(separator: "\n")
    }
}

/// Where a pack's material came from.
enum PackSource: String, Codable {
    case recording, audioFile, pdf, text

    /// What the server calls it.
    var serverKind: String {
        switch self {
        case .recording, .audioFile: return "lecture"
        case .pdf: return "pdf"
        case .text: return "text"
        }
    }

    var label: String {
        switch self {
        case .recording: return "Recorded"
        case .audioFile: return "Audio"
        case .pdf: return "PDF"
        case .text: return "Text"
        }
    }

    var symbol: String {
        switch self {
        case .recording: return "mic"
        case .audioFile: return "waveform"
        case .pdf: return "doc.text"
        case .text: return "text.alignleft"
        }
    }
}

/// One question and answer in a pack's Ask conversation.
struct AskTurn: Codable, Hashable, Identifiable {
    var id = UUID()
    let fromStudent: Bool
    let text: String
    /// For answers: false when the material didn't cover it.
    var inMaterial: Bool = true
}

/// A saved study pack with the student's progress on it.
struct SavedPack: Codable, Identifiable, Hashable {
    let id: UUID
    let createdAt: Date
    let source: PackSource
    /// Recording length in seconds, or 0.
    var duration: TimeInterval = 0
    /// PDF pages used, or 0.
    var pageCount: Int = 0
    /// The transcript, pasted text or the PDF's text. Empty for a scanned PDF with no text layer.
    var sourceText: String = ""
    /// File name of the recording in Documents/audio, if there is one.
    var audioFile: String? = nil
    var payload: PackPayload
    /// Indexes of flashcards they marked "Got it".
    var known: Set<Int> = []
    var bestQuizScore: Int? = nil
    var lastOpenedAt: Date? = nil
    var conversation: [AskTurn] = []

    var title: String { payload.title }

    /// Share of flashcards marked known, 0 to 100.
    var mastery: Int {
        guard !payload.flashcards.isEmpty else { return 0 }
        let count = known.filter { $0 < payload.flashcards.count }.count
        return Int((Double(count) / Double(payload.flashcards.count) * 100).rounded())
    }

    /// "RECORDED · 52 MIN · 21 NOV" for list rows.
    var metaLine: String {
        var parts = [source.label]
        if duration > 0 { parts.append(TimeText.short(duration)) }
        if pageCount > 0 { parts.append("\(pageCount) pages") }
        parts.append(MetaDate.short(createdAt))
        return parts.joined(separator: " · ")
    }

    /// What Ask sends as context: the full source when we have it, otherwise the notes.
    var askMaterial: String {
        sourceText.count >= 200 ? sourceText : payload.plainText
    }
}
