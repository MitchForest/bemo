import Foundation

#if canImport(AVFoundation)
import AVFoundation

/// On-device text-to-speech using `AVSpeechSynthesizer`.
///
/// Wraps the synthesizer in an actor for safe concurrent access. Playback is
/// fire-and-forget — the caller says "speak this" and the provider handles
/// audio session activation and voice selection internally.
public actor TTSProvider {
    private let synthesizer = AVSpeechSynthesizer()

    public init() {}

    /// Speak the given text aloud on device.
    ///
    /// Returns after the utterance finishes or is interrupted. Configures the
    /// audio session for playback automatically.
    public func speak(
        text: String,
        language: String = "en-US",
        rate: Float = AVSpeechUtteranceDefaultSpeechRate
    ) async {
        stop()
        configureAudioSessionForPlayback()

        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: language)
        utterance.rate = rate

        let delegate = SynthesizerDelegate()
        synthesizer.delegate = delegate

        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            delegate.onFinish = {
                continuation.resume()
            }
            synthesizer.speak(utterance)
        }

        synthesizer.delegate = nil
        deactivateAudioSessionIfNeeded()
    }

    /// Stop any in-progress speech immediately.
    public func stop() {
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
        deactivateAudioSessionIfNeeded()
    }

    #if os(iOS)
    private func configureAudioSessionForPlayback() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default, options: [.duckOthers])
        try? session.setActive(true, options: [])
    }

    private func deactivateAudioSessionIfNeeded() {
        try? AVAudioSession.sharedInstance().setActive(
            false,
            options: [.notifyOthersOnDeactivation]
        )
    }
    #else
    private func configureAudioSessionForPlayback() {}
    private func deactivateAudioSessionIfNeeded() {}
    #endif
}

/// Bridges `AVSpeechSynthesizerDelegate` callbacks to a completion closure.
private final class SynthesizerDelegate: NSObject, AVSpeechSynthesizerDelegate {
    nonisolated(unsafe) var onFinish: (@Sendable () -> Void)?

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        onFinish?()
        onFinish = nil
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        onFinish?()
        onFinish = nil
    }
}

#else

/// Unavailable stub for platforms without AVFoundation.
public actor TTSProvider {

    public init() {}

    public func speak(text: String, language: String = "en-US", rate: Float = 0.5) async {
        // No-op on unsupported platforms.
    }

    public func stop() {}

}

#endif
