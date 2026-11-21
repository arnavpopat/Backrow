import AVFoundation
import UIKit
import Combine

/// Records a lecture to an AAC file in Documents/audio. Keeps going with the screen locked
/// (UIBackgroundModes audio), pauses on a phone call, and publishes levels for the meter.
@MainActor
final class Recorder: NSObject, ObservableObject {
    enum State: Equatable { case idle, recording, paused, finished }

    @Published private(set) var state: State = .idle
    @Published private(set) var elapsed: TimeInterval = 0
    /// Recent levels, 0 to 1, oldest first.
    @Published private(set) var levels: [Float] = Array(repeating: 0.05, count: 48)
    @Published var errorMessage: String?

    private var recorder: AVAudioRecorder?
    private var timer: Timer?
    private(set) var fileName: String?
    private var interruptionObserver: NSObjectProtocol?

    static func requestPermission() async -> Bool {
        await withCheckedContinuation { continuation in
            AVAudioApplication.requestRecordPermission { granted in
                continuation.resume(returning: granted)
            }
        }
    }

    func start() async {
        guard state == .idle else { return }
        guard await Self.requestPermission() else {
            errorMessage = "Backrow needs the microphone to record lectures. Turn it on in Settings > Backrow."
            return
        }
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetooth])
            try session.setActive(true)
        } catch {
            errorMessage = "The microphone couldn't start. \(error.localizedDescription)"
            return
        }

        let name = "lecture-\(UUID().uuidString.prefix(8)).m4a"
        let url = Library.audioDirectory.appendingPathComponent(name)
        // 16 kHz mono AAC: plenty for speech recognition, about 15 MB an hour.
        let settings: [String: Any] = [
            AVFormatIDKey: kAudioFormatMPEG4AAC,
            AVSampleRateKey: 16_000,
            AVNumberOfChannelsKey: 1,
            AVEncoderBitRateKey: 32_000,
            AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue,
        ]
        do {
            let recorder = try AVAudioRecorder(url: url, settings: settings)
            recorder.isMeteringEnabled = true
            guard recorder.record(forDuration: AppConfig.maxRecordingSeconds) else {
                errorMessage = "The recording couldn't start. Try again."
                return
            }
            self.recorder = recorder
            fileName = name
            state = .recording
            startTimer()
            observeInterruptions()
        } catch {
            errorMessage = "The recording couldn't start. \(error.localizedDescription)"
        }
    }

    func pause() {
        guard state == .recording else { return }
        recorder?.pause()
        state = .paused
    }

    func resume() {
        guard state == .paused else { return }
        recorder?.record()
        state = .recording
    }

    /// Stops and returns the file name and length, or nil if nothing was recorded.
    func finish() -> (file: String, duration: TimeInterval)? {
        let duration = recorder?.currentTime ?? elapsed
        recorder?.stop()
        stopTimer()
        state = .finished
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        guard let fileName, duration >= 1 else { return nil }
        return (fileName, max(duration, elapsed))
    }

    /// Stops and deletes the recording.
    func discard() {
        recorder?.stop()
        recorder?.deleteRecording()
        stopTimer()
        state = .idle
        elapsed = 0
        fileName = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func startTimer() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
        if let interruptionObserver { NotificationCenter.default.removeObserver(interruptionObserver) }
        interruptionObserver = nil
    }

    private func tick() {
        guard let recorder else { return }
        if state == .recording {
            if !recorder.isRecording {
                // Hit the maximum length.
                state = .paused
                return
            }
            recorder.updateMeters()
            let power = recorder.averagePower(forChannel: 0) // -160...0 dB
            let level = max(0.05, min(1, (power + 55) / 50))
            levels.removeFirst()
            levels.append(level)
        }
        elapsed = recorder.currentTime > 0 ? recorder.currentTime : elapsed
    }

    private func observeInterruptions() {
        interruptionObserver = NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification, object: nil, queue: .main
        ) { [weak self] note in
            guard let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
                  let type = AVAudioSession.InterruptionType(rawValue: raw) else { return }
            Task { @MainActor in
                guard let self else { return }
                if type == .began, self.state == .recording {
                    self.state = .paused
                    self.errorMessage = "Recording paused for a call. Tap Resume to carry on."
                }
            }
        }
    }
}
