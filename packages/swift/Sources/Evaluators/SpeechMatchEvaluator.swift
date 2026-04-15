import Core

/// Grade spoken responses against expected text with phonetic normalization.
///
/// Applies speech-specific normalization (filler word removal, article stripping,
/// homophone resolution) before Levenshtein distance comparison. Uses a lower
/// default threshold (0.7) than FuzzyMatch (0.8) because speech-to-text output
/// has more variance. Deliberately errs toward accepting.
public struct SpeechMatchEvaluator: EvaluatorProtocol, Sendable {
    public var threshold: Double

    public init(threshold: Double = 0.7) {
        self.threshold = min(max(threshold, 0.0), 1.0)
    }

    public func evaluate(
        expected: String,
        response: String,
        context: EvaluationContext
    ) async throws(EvaluatorError) -> Grade {
        let normalizedExpected = PhoneticNormalization.normalize(expected)
        let normalizedResponse = PhoneticNormalization.normalize(response)

        guard !normalizedResponse.isEmpty else {
            return Grade(
                correct: false,
                score: 0.0,
                feedback: "The word is '\(expected)'.",
                confidence: 1.0
            )
        }

        let score = LevenshteinDistance.similarity(normalizedExpected, normalizedResponse)

        if score >= threshold {
            return Grade(
                correct: true,
                score: score,
                feedback: "Great pronunciation!",
                confidence: 1.0
            )
        } else if score >= 0.5 {
            return Grade(
                correct: false,
                score: score,
                feedback: "Close! You said '\(response)' — the word is '\(expected)'.",
                confidence: 1.0
            )
        } else {
            return Grade(
                correct: false,
                score: score,
                feedback: "Try again — the word is '\(expected)'.",
                confidence: 1.0
            )
        }
    }
}
