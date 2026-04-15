/// Permission state for speech recognition and microphone access.
public enum SpeechPermissionState: Sendable, Equatable {
    case notDetermined
    case granted
    case denied
    case restricted
}
