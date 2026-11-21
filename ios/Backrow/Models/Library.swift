import Foundation

/// All saved packs, kept in Documents/packs.json. Recordings live in Documents/audio.
@MainActor
final class Library: ObservableObject {
    @Published private(set) var packs: [SavedPack] = []

    /// Packs made on the free plan. Counted when a pack is made, not lowered by deleting one.
    @Published private(set) var freePacksUsed: Int {
        didSet { UserDefaults.standard.set(freePacksUsed, forKey: Self.usedKey) }
    }

    /// Ask questions used on the free plan, so free users can try Ask before paying.
    @Published private(set) var freeQuestionsUsed: Int {
        didSet { UserDefaults.standard.set(freeQuestionsUsed, forKey: Self.questionsKey) }
    }

    private static let usedKey = "freePacksUsed"
    private static let questionsKey = "freeQuestionsUsed"
    private let fileURL: URL

    static var documents: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    static var audioDirectory: URL {
        let url = documents.appendingPathComponent("audio", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    init() {
        fileURL = Self.documents.appendingPathComponent("packs.json")
        freePacksUsed = UserDefaults.standard.integer(forKey: Self.usedKey)
        freeQuestionsUsed = UserDefaults.standard.integer(forKey: Self.questionsKey)
        load()
    }

    var freePacksLeft: Int { max(0, AppConfig.freePacks - freePacksUsed) }
    var freeQuestionsLeft: Int { max(0, AppConfig.freeQuestions - freeQuestionsUsed) }

    func countFreeQuestion() { freeQuestionsUsed += 1 }

    func pack(id: UUID) -> SavedPack? {
        packs.first { $0.id == id }
    }

    /// Courses in the order they were last used, for the library filter.
    var courses: [String] {
        var seen = Set<String>()
        return packs.compactMap { pack in
            let course = pack.payload.course
            return seen.insert(course).inserted ? course : nil
        }
    }

    @discardableResult
    func add(_ pack: SavedPack, countsAsFree: Bool) -> SavedPack {
        packs.insert(pack, at: 0)
        if countsAsFree { freePacksUsed += 1 }
        save()
        return pack
    }

    func delete(id: UUID) {
        if let pack = pack(id: id), let file = pack.audioFile {
            try? FileManager.default.removeItem(at: Self.audioDirectory.appendingPathComponent(file))
        }
        packs.removeAll { $0.id == id }
        save()
    }

    func rename(id: UUID, to title: String) {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        update(id) { pack in
            let old = pack.payload
            pack.payload = PackPayload(title: trimmed, course: old.course, summary: old.summary, sections: old.sections,
                                       keyTerms: old.keyTerms, mindMap: old.mindMap, flagged: old.flagged,
                                       flashcards: old.flashcards, quiz: old.quiz, sample: old.sample)
        }
    }

    func mark(card index: Int, known: Bool, in id: UUID) {
        update(id) { pack in
            if known { pack.known.insert(index) } else { pack.known.remove(index) }
            pack.lastOpenedAt = Date()
        }
    }

    func recordQuiz(score: Int, in id: UUID) {
        update(id) { pack in
            pack.bestQuizScore = max(pack.bestQuizScore ?? 0, score)
            pack.lastOpenedAt = Date()
        }
    }

    func append(_ turn: AskTurn, in id: UUID) {
        update(id) { $0.conversation.append(turn) }
    }

    func clearConversation(in id: UUID) {
        update(id) { $0.conversation = [] }
    }

    func touch(_ id: UUID) {
        update(id) { $0.lastOpenedAt = Date() }
    }

    /// Me > Reset demo: deletes every pack and recording and the free count.
    func reset() {
        for pack in packs { if let file = pack.audioFile { try? FileManager.default.removeItem(at: Self.audioDirectory.appendingPathComponent(file)) } }
        packs = []
        freePacksUsed = 0
        freeQuestionsUsed = 0
        save()
    }

    private func update(_ id: UUID, _ change: (inout SavedPack) -> Void) {
        guard let index = packs.firstIndex(where: { $0.id == id }) else { return }
        change(&packs[index])
        save()
    }

    private func load() {
        guard let data = try? Data(contentsOf: fileURL) else { return }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        packs = (try? decoder.decode([SavedPack].self, from: data)) ?? []
    }

    private func save() {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(packs) else { return }
        try? data.write(to: fileURL, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }
}
