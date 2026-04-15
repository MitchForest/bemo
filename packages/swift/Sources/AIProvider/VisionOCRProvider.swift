import Core
import Foundation

#if canImport(UIKit) && canImport(Vision)
import UIKit
import Vision

/// On-device handwriting recognition using the Vision framework.
///
/// Uses `VNRecognizeTextRequest` with `.accurate` recognition level and English
/// language hints. Returns the top recognized text candidate and its confidence.
public actor VisionOCRProvider {

    public init() {}

    /// Recognize handwritten text from image data.
    ///
    /// - Parameter imageData: PNG or JPEG image data from PencilKit canvas export.
    /// - Returns: The recognized text and confidence score.
    /// - Throws: `AIProviderError.ocrFailed` if the image is invalid or no text is recognized.
    public func recognizeHandwriting(imageData: Data) async throws(AIProviderError) -> TextRecognitionResult {
        guard let uiImage = UIImage(data: imageData),
              let cgImage = uiImage.cgImage else {
            throw .ocrFailed("Invalid image data")
        }

        let (text, confidence) = try await recognizeText(from: cgImage)
        return TextRecognitionResult(text: text, confidence: Double(confidence))
    }

    // MARK: - Private

    private func recognizeText(from cgImage: CGImage) async throws(AIProviderError) -> (String, Float) {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.recognitionLanguages = ["en-US"]
        request.usesLanguageCorrection = true

        let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])

        do {
            try handler.perform([request])
        } catch {
            throw AIProviderError.ocrFailed(error.localizedDescription)
        }

        guard let observations = request.results,
              !observations.isEmpty else {
            throw AIProviderError.ocrFailed("No text recognized")
        }

        // Phase 3 only supports single-token handwritten answers (words and simple numbers).
        // Join multiple observations without separators so split glyph groups still grade correctly.
        let candidates = observations.compactMap { $0.topCandidates(1).first }
        guard !candidates.isEmpty else {
            throw AIProviderError.ocrFailed("No text recognized")
        }

        let recognizedText = candidates
            .map(\.string)
            .joined()
            .trimmingCharacters(in: .whitespacesAndNewlines)

        guard !recognizedText.isEmpty else {
            throw AIProviderError.ocrFailed("No text recognized")
        }

        let confidence = candidates.map(\.confidence).min() ?? 0.0
        return (recognizedText, confidence)
    }
}

#else

/// Unavailable stub for non-iOS platforms.
public actor VisionOCRProvider {

    public init() {}

    public func recognizeHandwriting(imageData _: Data) async throws(AIProviderError) -> TextRecognitionResult {
        throw .ocrFailed("Vision OCR is only available on iOS")
    }
}

#endif
