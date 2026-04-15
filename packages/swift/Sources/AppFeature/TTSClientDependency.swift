import AIProvider
import ComposableArchitecture
import Foundation

/// TCA dependency for on-device text-to-speech playback.
///
/// Fire-and-forget playback — the caller says "speak this text" and the provider
/// handles audio session and voice selection internally. This is for the review
/// loop (hear a word), not for generating audio data files.
public struct TTSClient: Sendable {
    /// Speak the given text aloud. Returns when speech finishes or is interrupted.
    public var speak: @Sendable (_ text: String, _ language: String, _ rate: Float) async -> Void

    /// Stop any in-progress speech immediately.
    public var stop: @Sendable () async -> Void

    public init(
        speak: @escaping @Sendable (String, String, Float) async -> Void,
        stop: @escaping @Sendable () async -> Void
    ) {
        self.speak = speak
        self.stop = stop
    }
}

// MARK: - TCA Dependency

private enum TTSClientKey: DependencyKey {
    static var liveValue: TTSClient {
        let provider = TTSProvider()
        return TTSClient(
            speak: { text, language, rate in
                await provider.speak(text: text, language: language, rate: rate)
            },
            stop: {
                await provider.stop()
            }
        )
    }

    static var testValue: TTSClient {
        TTSClient(
            speak: { _, _, _ in },
            stop: {}
        )
    }
}

extension DependencyValues {
    public var ttsClient: TTSClient {
        get { self[TTSClientKey.self] }
        set { self[TTSClientKey.self] = newValue }
    }
}
