import Core
import Foundation

#if canImport(Speech) && canImport(AVFoundation)
@preconcurrency import AVFoundation
@preconcurrency import Speech

/// On-device speech recognition using the Speech framework.
///
/// Uses `SFSpeechRecognizer` with on-device recognition (no network). Manages
/// the `AVAudioEngine` for microphone capture and feeds buffers into a
/// recognition request in real-time. Silence detection auto-stops recording
/// after a configurable timeout.
public final class SpeechRecognitionProvider: Sendable {
    private let locale: Locale
    private let silenceTimeout: Duration

    public init(locale: Locale = Locale(identifier: "en-US"), silenceTimeout: Duration = .seconds(3)) {
        self.locale = locale
        self.silenceTimeout = silenceTimeout
    }

    // MARK: - Permission

    public func requestPermission() async -> Bool {
        let speechGranted = await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status == .authorized)
            }
        }

        guard speechGranted else { return false }

        let micGranted = await withCheckedContinuation { continuation in
            AVAudioApplication.requestRecordPermission { granted in
                continuation.resume(returning: granted)
            }
        }

        return micGranted
    }

    public func permissionStatus() -> SpeechPermissionState {
        let speechStatus = SFSpeechRecognizer.authorizationStatus()
        switch speechStatus {
        case .notDetermined:
            return .notDetermined
        case .denied:
            return .denied
        case .restricted:
            return .restricted
        case .authorized:
            let micStatus = AVAudioApplication.shared.recordPermission
            switch micStatus {
            case .undetermined:
                return .notDetermined
            case .denied:
                return .denied
            case .granted:
                return .granted
            @unknown default:
                return .notDetermined
            }
        @unknown default:
            return .notDetermined
        }
    }

    // MARK: - Live Transcription

    /// Start listening and return an `AsyncStream` of partial transcription results.
    ///
    /// The stream yields intermediate results as the user speaks. The stream
    /// finishes when silence timeout fires, the result is final, or an error
    /// occurs. The caller receives partial results for live preview.
    public func startListening() throws(AIProviderError) -> (
        stream: AsyncStream<SpeechTranscriptionResult>,
        session: SpeechSession
    ) {
        guard let speechRecognizer = SFSpeechRecognizer(locale: locale),
              speechRecognizer.isAvailable else {
            throw .speechRecognitionFailed("Speech recognition is not available on this device")
        }

        let session = SpeechSession()
        let silenceTimeout = self.silenceTimeout

        // Silence timer lives in the session so it's accessible from @Sendable
        // closures without capturing a mutable local var.
        let timerHolder = SilenceTimerHolder()

        let stream = AsyncStream<SpeechTranscriptionResult> { continuation in
            // All AVAudioEngine work happens here, inside the closure, avoiding
            // actor-boundary captures.
            let engine = AVAudioEngine()
            let request = SFSpeechAudioBufferRecognitionRequest()
            request.shouldReportPartialResults = true
            request.requiresOnDeviceRecognition = true

            let inputNode = engine.inputNode
            let recordingFormat = inputNode.outputFormat(forBus: 0)
            let recordingURL = Self.makeTemporaryRecordingURL()

            do {
                try Self.configureAudioSessionForRecording()
            } catch {
                continuation.finish()
                return
            }

            let audioFile: AVAudioFile
            do {
                try FileManager.default.createDirectory(
                    at: recordingURL.deletingLastPathComponent(),
                    withIntermediateDirectories: true,
                    attributes: nil
                )
                audioFile = try AVAudioFile(forWriting: recordingURL, settings: recordingFormat.settings)
            } catch {
                session.stop()
                continuation.finish()
                return
            }

            inputNode.installTap(onBus: 0, bufferSize: 1024, format: recordingFormat) { buffer, _ in
                request.append(buffer)
                try? audioFile.write(from: buffer)
            }

            func resetSilenceTimer() {
                timerHolder.reset(timeout: silenceTimeout) {
                    continuation.finish()
                }
            }

            let recognitionTask = speechRecognizer.recognitionTask(with: request) { result, error in
                if let result {
                    let text = result.bestTranscription.formattedString
                    let confidence = result.bestTranscription.segments.last?.confidence ?? 0.0

                    let transcriptionResult = SpeechTranscriptionResult(
                        text: text,
                        confidence: Double(confidence)
                    )
                    session.updateLatest(transcriptionResult)
                    continuation.yield(transcriptionResult)
                    resetSilenceTimer()

                    if result.isFinal {
                        timerHolder.cancel()
                        continuation.finish()
                    }
                }

                if error != nil {
                    timerHolder.cancel()
                    continuation.finish()
                }
            }

            session.configure(
                engine: engine,
                request: request,
                task: recognitionTask,
                recordingFileURL: recordingURL
            )

            do {
                try engine.start()
                resetSilenceTimer()
            } catch {
                timerHolder.cancel()
                session.stop()
                continuation.finish()
            }

            continuation.onTermination = { _ in
                timerHolder.cancel()
                session.stop()
            }
        }

        return (stream, session)
    }
}

/// Manages the lifecycle of a single speech recognition session.
///
/// Held by the caller so they can stop recording and retrieve the final
/// transcription. All mutable state is behind an `NSLock` for thread safety.
public final class SpeechSession: Sendable {
    // Guarded by `lock` — never accessed outside `withLock`.
    private let lock = NSLock()
    nonisolated(unsafe) private var engine: AVAudioEngine?
    nonisolated(unsafe) private var request: SFSpeechAudioBufferRecognitionRequest?
    nonisolated(unsafe) private var task: SFSpeechRecognitionTask?
    nonisolated(unsafe) private var recordedFileURL: URL?
    nonisolated(unsafe) private var latestResult = SpeechTranscriptionResult(text: "", confidence: 0.0)
    nonisolated(unsafe) private var hasStopped = false

    public init() {}

    private func withLock<T>(_ body: () -> T) -> T {
        lock.lock()
        defer { lock.unlock() }
        return body()
    }

    func configure(
        engine: AVAudioEngine,
        request: SFSpeechAudioBufferRecognitionRequest,
        task: SFSpeechRecognitionTask,
        recordingFileURL: URL
    ) {
        withLock {
            self.engine = engine
            self.request = request
            self.task = task
            self.recordedFileURL = recordingFileURL
            self.hasStopped = false
        }
    }

    func updateLatest(_ result: SpeechTranscriptionResult) {
        withLock {
            latestResult = result
        }
    }

    /// Stop the recording and return the best transcription so far.
    @discardableResult
    public func stop() -> SpeechTranscriptionResult {
        withLock {
            guard !hasStopped else {
                return latestResult
            }
            hasStopped = true
            task?.cancel()
            request?.endAudio()
            engine?.stop()
            engine?.inputNode.removeTap(onBus: 0)
            let result = latestResult
            engine = nil
            request = nil
            task = nil
            Self.deactivateAudioSessionIfNeeded()
            return result
        }
    }

    public var recordingFileURL: URL? {
        withLock { recordedFileURL }
    }

    #if os(iOS)
    private static func deactivateAudioSessionIfNeeded() {
        try? AVAudioSession.sharedInstance().setActive(
            false,
            options: [.notifyOthersOnDeactivation]
        )
    }
    #else
    private static func deactivateAudioSessionIfNeeded() {}
    #endif
}

/// Thread-safe holder for the silence detection timer.
///
/// Wraps a `Task` behind a lock so it can be safely captured in `@Sendable`
/// closures without introducing a mutable local var capture.
private final class SilenceTimerHolder: Sendable {
    private let lock = NSLock()
    nonisolated(unsafe) private var timer: Task<Void, Never>?

    func reset(timeout: Duration, onTimeout: @escaping @Sendable () -> Void) {
        lock.lock()
        timer?.cancel()
        timer = Task {
            try? await Task.sleep(for: timeout)
            guard !Task.isCancelled else { return }
            onTimeout()
        }
        lock.unlock()
    }

    func cancel() {
        lock.lock()
        timer?.cancel()
        timer = nil
        lock.unlock()
    }
}

private extension SpeechRecognitionProvider {
    static func makeTemporaryRecordingURL() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("speech-recordings", isDirectory: true)
            .appendingPathComponent("\(UUID().uuidString).caf")
    }

    #if os(iOS)
    static func configureAudioSessionForRecording() throws {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.record, mode: .measurement, options: [.duckOthers])
        try session.setActive(true, options: [])
    }
    #else
    static func configureAudioSessionForRecording() throws {}
    #endif
}

#else

/// Unavailable stub for platforms without Speech framework.
public final class SpeechRecognitionProvider: Sendable {

    public init(locale: Locale = Locale(identifier: "en-US"), silenceTimeout: Duration = .seconds(3)) {}

    public func requestPermission() async -> Bool { false }

    public func permissionStatus() -> SpeechPermissionState { .denied }

    public func startListening() throws(AIProviderError) -> (
        stream: AsyncStream<SpeechTranscriptionResult>,
        session: SpeechSession
    ) {
        throw .speechRecognitionFailed("Speech recognition is only available on iOS")
    }
}

/// Stub session for non-iOS platforms.
public final class SpeechSession: Sendable {
    public init() {}

    @discardableResult
    public func stop() -> SpeechTranscriptionResult {
        SpeechTranscriptionResult(text: "", confidence: 0.0)
    }

}

#endif
