import AIProvider
import ComposableArchitecture
import Core
import Foundation

/// TCA dependency for on-device handwriting recognition.
///
/// OCR is a preprocessing step in the review flow — it converts canvas image data
/// to text before the evaluator chain runs. This keeps evaluators pure string-in/string-out.
public struct OCRClient: Sendable {
    /// Recognize handwritten text from image data.
    public var recognizeHandwriting: @Sendable (Data) async throws -> TextRecognitionResult

    public init(
        recognizeHandwriting: @escaping @Sendable (Data) async throws -> TextRecognitionResult
    ) {
        self.recognizeHandwriting = recognizeHandwriting
    }
}

// MARK: - TCA Dependency

private enum OCRClientKey: DependencyKey {
    static var liveValue: OCRClient {
        let provider = VisionOCRProvider()
        return OCRClient { imageData in
            try await provider.recognizeHandwriting(imageData: imageData)
        }
    }

    static var testValue: OCRClient {
        OCRClient { _ in
            TextRecognitionResult(text: "test", confidence: 1.0)
        }
    }
}

extension DependencyValues {
    public var ocrClient: OCRClient {
        get { self[OCRClientKey.self] }
        set { self[OCRClientKey.self] = newValue }
    }
}
