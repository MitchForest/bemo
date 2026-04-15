/// A typed user response captured during review.
///
/// Review storage uses this value rather than stringly ad hoc fields so the
/// response pipeline can distinguish text, selections, handwriting, and speech
/// without inferred conventions.
public enum UserResponse: Sendable, Equatable, Hashable, Codable {
    case recall(correct: Bool)
    case selection(String)
    case text(String)
    case handwriting(imageFilePath: String)
    case handwritingWithWork(workImageFilePath: String, answerText: String?)
    case speech(audioFilePath: String)
    case compositionText(String)
    case compositionSpeech(audioFilePath: String)

    public var responseMode: ResponseMode {
        switch self {
        case .recall:
            .recall
        case .selection:
            .select
        case .text:
            .type
        case .handwriting:
            .handwrite
        case .handwritingWithWork:
            .handwriteWithWork
        case .speech:
            .speak
        case .compositionText, .compositionSpeech:
            .compose
        }
    }
}
