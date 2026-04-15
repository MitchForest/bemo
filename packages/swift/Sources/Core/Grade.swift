/// The result of evaluating a user's response against an expected answer.
public struct Grade: Sendable, Equatable, Hashable, Codable {
    /// Whether the response was considered correct.
    public var correct: Bool

    /// Normalized score from 0.0 (completely wrong) to 1.0 (perfect).
    public var score: Double

    /// Human-readable feedback for the user.
    public var feedback: String

    /// Evaluator's confidence in this grade (0.0–1.0). 1.0 for deterministic evaluators.
    public var confidence: Double

    public init(correct: Bool, score: Double, feedback: String = "", confidence: Double = 1.0) {
        self.correct = correct
        self.score = min(max(score, 0.0), 1.0)
        self.feedback = feedback
        self.confidence = min(max(confidence, 0.0), 1.0)
    }
}
