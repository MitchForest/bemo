/// Result from OCR or handwriting recognition.
public struct TextRecognitionResult: Sendable, Equatable, Hashable, Codable {
    public var text: String
    public var confidence: Double

    public init(text: String, confidence: Double) {
        self.text = text
        self.confidence = min(max(confidence, 0.0), 1.0)
    }
}

/// Result from speech transcription.
public struct SpeechTranscriptionResult: Sendable, Equatable, Hashable, Codable {
    public var text: String
    public var confidence: Double

    public init(text: String, confidence: Double) {
        self.text = text
        self.confidence = min(max(confidence, 0.0), 1.0)
    }
}

public enum AIProviderError: Error, Sendable, Equatable {
    case unavailable
    case generationFailed(String)
    case composeGradingFailed(String)
    case semanticMatchFailed(String)
    case ocrFailed(String)
    case speechRecognitionFailed(String)
}
