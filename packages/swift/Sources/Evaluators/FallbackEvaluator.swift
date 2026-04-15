import Core

/// Composable evaluator that tries evaluators in sequence, stopping at the first
/// confident result.
///
/// When an evaluator throws `llmUnavailable` or `llmTimeout`, moves to the next.
/// When an evaluator returns a grade below the confidence threshold, moves to the next.
/// If all evaluators fail, returns a self-grade sentinel (confidence 0.0).
public struct FallbackEvaluator: EvaluatorProtocol, Sendable {
    private let evaluators: [any EvaluatorProtocol]
    private let confidenceThreshold: Double

    public init(
        evaluators: [any EvaluatorProtocol],
        confidenceThreshold: Double = 0.6
    ) {
        self.evaluators = evaluators
        self.confidenceThreshold = confidenceThreshold
    }

    public func evaluate(
        expected: String,
        response: String,
        context: EvaluationContext
    ) async throws(EvaluatorError) -> Grade {
        for evaluator in evaluators {
            do {
                let grade = try await evaluator.evaluate(
                    expected: expected,
                    response: response,
                    context: context
                )
                if grade.confidence >= confidenceThreshold {
                    return grade
                }
                // Low confidence — try the next evaluator
            } catch EvaluatorError.llmUnavailable {
                continue
            } catch EvaluatorError.llmTimeout {
                continue
            } catch EvaluatorError.llmFailed {
                continue
            }
        }

        // All evaluators exhausted — return self-grade sentinel
        return Grade(
            correct: false,
            score: 0.0,
            feedback: "We couldn't grade this automatically. The expected answer is '\(expected)'.",
            confidence: 0.0
        )
    }
}
