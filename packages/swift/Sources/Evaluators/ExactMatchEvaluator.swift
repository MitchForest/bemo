import Core

/// Evaluator that normalizes text and checks for exact equality.
/// Deterministic — confidence is always 1.0.
public struct ExactMatchEvaluator: EvaluatorProtocol, Sendable {
    public var stripPunctuation: Bool

    public init(stripPunctuation: Bool = false) {
        self.stripPunctuation = stripPunctuation
    }

    public func evaluate(
        expected: String,
        response: String,
        context: EvaluationContext
    ) async throws(EvaluatorError) -> Grade {
        let options = NormalizationOptions(stripPunctuation: stripPunctuation)
        let normalizedExpected = StringNormalization.normalize(expected, options: options)
        let normalizedResponse = StringNormalization.normalize(response, options: options)

        if normalizedExpected == normalizedResponse {
            return Grade(correct: true, score: 1.0, feedback: "Correct!", confidence: 1.0)
        } else {
            return Grade(
                correct: false,
                score: 0.0,
                feedback: "The answer is '\(expected)'.",
                confidence: 1.0
            )
        }
    }
}
