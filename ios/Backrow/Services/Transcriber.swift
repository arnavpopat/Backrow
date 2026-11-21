import AVFoundation
import Speech

enum TranscriberError: LocalizedError {
    case notAllowed
    case unavailable
    case unreadable
    case nothingHeard

    var errorDescription: String? {
        switch self {
        case .notAllowed: return "Backrow needs speech recognition to turn the recording into text. Turn it on in Settings > Backrow."
        case .unavailable: return "Speech recognition isn't available for this language on this iPhone right now. Try again in a minute."
        case .unreadable: return "That audio file couldn't be opened. Try an .m4a, .mp3 or .wav file."
        case .nothingHeard: return "We couldn't hear any speech in that recording. Sit closer to the speaker next time."
        }
    }
}

/// Turns a recording into text on the iPhone with Apple's speech recognizer, in 50-second chunks
/// (each recognition request is kept short so it works on every device). On-device when the iPhone
/// supports it for this language; otherwise Apple's speech service. Backrow's server never gets the audio.
enum Transcriber {
    private static let chunkSeconds = 50.0

    static func requestAuthorization() async -> Bool {
        if SFSpeechRecognizer.authorizationStatus() == .authorized { return true }
        return await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status == .authorized)
            }
        }
    }

    /// `progress` is called with 0 to 1 as chunks finish.
    static func transcribe(fileURL: URL, progress: @escaping (Double) -> Void) async throws -> String {
        guard await requestAuthorization() else { throw TranscriberError.notAllowed }
        guard let recognizer = SFSpeechRecognizer(locale: Locale.current) ?? SFSpeechRecognizer(locale: Locale(identifier: "en-US")),
              recognizer.isAvailable else {
            throw TranscriberError.unavailable
        }

        let file: AVAudioFile
        do {
            file = try AVAudioFile(forReading: fileURL)
        } catch {
            throw TranscriberError.unreadable
        }
        let format = file.processingFormat
        let totalFrames = file.length
        guard totalFrames > 0 else { throw TranscriberError.unreadable }
        let chunkFrames = AVAudioFramePosition(format.sampleRate * chunkSeconds)

        var pieces: [String] = []
        var failures = 0
        var chunks = 0
        var position: AVAudioFramePosition = 0
        while position < totalFrames {
            try Task.checkCancellation()
            let length = min(chunkFrames, totalFrames - position)
            file.framePosition = position
            chunks += 1
            do {
                let text = try await recognize(file: file, frames: length, format: format, recognizer: recognizer)
                if !text.isEmpty { pieces.append(text) }
            } catch is CancellationError {
                throw CancellationError()
            } catch {
                // One bad chunk shouldn't lose the whole lecture.
                failures += 1
                pieces.append("[inaudible]")
            }
            position += length
            progress(Double(position) / Double(totalFrames))
        }

        let joined = pieces.joined(separator: " ")
        if failures == chunks { throw TranscriberError.unavailable }
        guard joined.replacingOccurrences(of: "[inaudible]", with: "").count >= 20 else { throw TranscriberError.nothingHeard }
        return String(joined.prefix(AppConfig.maxTextCharacters))
    }

    private static func recognize(file: AVAudioFile, frames: AVAudioFramePosition, format: AVAudioFormat,
                                  recognizer: SFSpeechRecognizer) async throws -> String {
        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = false
        request.addsPunctuation = true
        request.taskHint = .dictation
        if recognizer.supportsOnDeviceRecognition {
            request.requiresOnDeviceRecognition = true
        }

        var remaining = frames
        let bufferSize: AVAudioFrameCount = 16_384
        while remaining > 0 {
            let count = AVAudioFrameCount(min(AVAudioFramePosition(bufferSize), remaining))
            guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: count) else { break }
            try file.read(into: buffer, frameCount: count)
            if buffer.frameLength == 0 { break }
            request.append(buffer)
            remaining -= AVAudioFramePosition(buffer.frameLength)
        }
        request.endAudio()

        let once = ResumeOnce()
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<String, Error>) in
                once.task = recognizer.recognitionTask(with: request) { result, error in
                    if let result, result.isFinal {
                        once.run { continuation.resume(returning: result.bestTranscription.formattedString) }
                    } else if let error {
                        let ns = error as NSError
                        // "No speech detected" on a quiet chunk is not a failure.
                        if ns.domain == "kAFAssistantErrorDomain" && (ns.code == 1110 || ns.code == 1101) {
                            once.run { continuation.resume(returning: "") }
                        } else {
                            once.run { continuation.resume(throwing: error) }
                        }
                    }
                }
            }
        } onCancel: {
            once.cancel()
        }
    }
}

/// Makes sure a continuation is resumed exactly once, and holds the task so it can be cancelled.
private final class ResumeOnce: @unchecked Sendable {
    private let lock = NSLock()
    private var done = false
    var task: SFSpeechRecognitionTask?

    func cancel() {
        lock.lock()
        let current = task
        lock.unlock()
        current?.cancel()
    }

    func run(_ body: () -> Void) {
        lock.lock()
        defer { lock.unlock() }
        guard !done else { return }
        done = true
        body()
    }
}
