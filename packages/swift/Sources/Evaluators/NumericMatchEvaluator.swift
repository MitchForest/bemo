import Core
import Foundation

/// Numeric equality evaluator for math fact grading.
/// Parses string responses as numbers and compares with optional tolerance.
/// Deterministic — confidence is always 1.0.
public struct NumericMatchEvaluator: EvaluatorProtocol, Sendable {
    public var tolerance: Double

    public init(tolerance: Double = 0.0) {
        self.tolerance = max(tolerance, 0.0)
    }

    public func evaluate(
        expected: String,
        response: String,
        context: EvaluationContext
    ) async throws(EvaluatorError) -> Grade {
        let trimmedExpected = expected.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedResponse = response.trimmingCharacters(in: .whitespacesAndNewlines)

        guard let expectedValue = Double(trimmedExpected) else {
            return Grade(
                correct: false,
                score: 0.0,
                feedback: "Unable to evaluate.",
                confidence: 1.0
            )
        }

        guard !trimmedResponse.isEmpty, let responseValue = Double(trimmedResponse) else {
            return Grade(
                correct: false,
                score: 0.0,
                feedback: "That doesn't look like a number.",
                confidence: 1.0
            )
        }

        if abs(expectedValue - responseValue) <= tolerance {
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
