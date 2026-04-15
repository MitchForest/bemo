import AIProvider
import ComposableArchitecture
import Core
import Foundation

/// TCA dependency for on-device speech recognition.
///
/// Speech recognition is a preprocessing step in the review flow — it converts
/// microphone audio to text before the evaluator chain runs. This mirrors the
/// `OCRClient` pattern for handwriting.
public struct SpeechClient: Sendable {
    /// Start listening and return a session ID plus a stream of partial results.
    public var startListening: @Sendable () async throws -> (
        id: UUID,
        stream: AsyncStream<SpeechTranscriptionResult>
    )

    /// Stop the active session and return its best transcription plus captured audio.
    public var stopListening: @Sendable (_ id: UUID) async -> (
        result: SpeechTranscriptionResult,
        recordingURL: URL?
    )

    /// Request microphone and speech recognition permissions.
    public var requestPermission: @Sendable () async -> Bool

    /// Check current permission state without prompting.
    public var permissionStatus: @Sendable () -> SpeechPermissionState

    public init(
        startListening: @escaping @Sendable () async throws -> (
            id: UUID,
            stream: AsyncStream<SpeechTranscriptionResult>
        ),
        stopListening: @escaping @Sendable (_ id: UUID) async -> (
            result: SpeechTranscriptionResult,
            recordingURL: URL?
        ),
        requestPermission: @escaping @Sendable () async -> Bool,
        permissionStatus: @escaping @Sendable () -> SpeechPermissionState
    ) {
        self.startListening = startListening
        self.stopListening = stopListening
        self.requestPermission = requestPermission
        self.permissionStatus = permissionStatus
    }
}

// MARK: - TCA Dependency

private enum SpeechClientKey: DependencyKey {
    static var liveValue: SpeechClient {
        let provider = SpeechRecognitionProvider()
        let registry = SpeechSessionRegistry()
        return SpeechClient(
            startListening: {
                let sessionID = UUID()
                let listening = try provider.startListening()
                await registry.store(listening.session, for: sessionID)
                return (sessionID, listening.stream)
            },
            stopListening: { id in
                guard let session = await registry.take(for: id) else {
                    return (SpeechTranscriptionResult(text: "", confidence: 0.0), nil)
                }

                let result = session.stop()
                return (result, session.recordingFileURL)
            },
            requestPermission: {
                await provider.requestPermission()
            },
            permissionStatus: {
                provider.permissionStatus()
            }
        )
    }

    static var testValue: SpeechClient {
        SpeechClient(
            startListening: {
                let sessionID = UUID()
                let result = SpeechTranscriptionResult(text: "test", confidence: 0.95)
                let stream = AsyncStream<SpeechTranscriptionResult> { continuation in
                    continuation.yield(result)
                    continuation.finish()
                }
                return (sessionID, stream)
            },
            stopListening: { _ in
                (SpeechTranscriptionResult(text: "test", confidence: 0.95), nil)
            },
            requestPermission: { true },
            permissionStatus: { .granted }
        )
    }
}

private actor SpeechSessionRegistry {
    private var sessions: [UUID: SpeechSession] = [:]

    func store(_ session: SpeechSession, for id: UUID) {
        sessions[id] = session
    }

    func take(for id: UUID) -> SpeechSession? {
        sessions.removeValue(forKey: id)
    }
}

extension DependencyValues {
    public var speechClient: SpeechClient {
        get { self[SpeechClientKey.self] }
        set { self[SpeechClientKey.self] = newValue }
    }
}
