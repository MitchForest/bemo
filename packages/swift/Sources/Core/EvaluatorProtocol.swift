/// An evaluator grades a user's response against an expected answer.
/// Evaluators are composable — they can fall through from exact to fuzzy to AI.
public protocol EvaluatorProtocol: Sendable {
    /// Evaluate a user's response.
    /// - Parameters:
    ///   - expected: The correct text answer after any modality-specific preprocessing.
    ///   - response: The user's text response after any modality-specific preprocessing.
    ///   - context: Optional context for richer grading (for example compose or semantic evaluation).
    /// - Returns: A grade with score, correctness, and feedback.
    func evaluate(
        expected: String,
        response: String,
        context: EvaluationContext
    ) async throws(EvaluatorError) -> Grade
}

/// Context passed to evaluators for richer grading (e.g., LLM needs the full entry).
public struct EvaluationContext: Sendable, Equatable {
    /// The word or concept being studied.
    public var targetTerm: String

    /// Additional context fields the evaluator might use.
    public var metadata: [String: String]

    public init(targetTerm: String = "", metadata: [String: String] = [:]) {
        self.targetTerm = targetTerm
        self.metadata = metadata
    }

    public static let empty = Self()
}

/// Typed errors from the evaluation pipeline.
public enum EvaluatorError: Error, Sendable, Equatable {
    case llmUnavailable
    case llmTimeout
    case llmFailed(String)
}
