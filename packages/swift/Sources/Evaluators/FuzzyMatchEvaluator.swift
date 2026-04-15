import Core

/// Levenshtein-distance-based evaluator that returns partial credit grades.
/// Deterministic — confidence is always 1.0.
public struct FuzzyMatchEvaluator: EvaluatorProtocol, Sendable {
    public var threshold: Double

    public init(threshold: Double = 0.8) {
        self.threshold = min(max(threshold, 0.0), 1.0)
    }

    public func evaluate(
        expected: String,
        response: String,
        context: EvaluationContext
    ) async throws(EvaluatorError) -> Grade {
        let normalizedExpected = StringNormalization.normalize(expected, options: .default)
        let normalizedResponse = StringNormalization.normalize(response, options: .default)

        let score = Self.similarity(normalizedExpected, normalizedResponse)

        if score >= threshold {
            return Grade(correct: true, score: score, feedback: "Correct!", confidence: 1.0)
        } else if score > 0 && !normalizedResponse.isEmpty {
            return Grade(
                correct: false,
                score: score,
                feedback: "Close! You wrote '\(response)' — the correct answer is '\(expected)'.",
                confidence: 1.0
            )
        } else {
            return Grade(
                correct: false,
                score: 0.0,
                feedback: "The answer is '\(expected)'.",
                confidence: 1.0
            )
        }
    }

    // MARK: - Levenshtein Distance (delegated to shared utility)

    /// Standard dynamic programming Levenshtein distance over unicode scalars.
    public static func levenshteinDistance(_ source: String, _ target: String) -> Int {
        LevenshteinDistance.distance(source, target)
    }

    /// Normalized similarity score (0.0–1.0).
    /// Returns 1.0 for identical strings and when both are empty.
    public static func similarity(_ source: String, _ target: String) -> Double {
        LevenshteinDistance.similarity(source, target)
    }
}
