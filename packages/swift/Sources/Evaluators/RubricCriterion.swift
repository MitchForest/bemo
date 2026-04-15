import Foundation

/// A single criterion in a grading rubric.
///
/// Rubric criteria are encoded as JSON in `EvaluationContext.metadata["rubric"]`
/// and decoded by `LLMRubricEvaluator` at evaluation time.
public struct RubricCriterion: Sendable, Equatable, Codable {
    // periphery:ignore
    public var name: String
    // periphery:ignore
    public var description: String
    // periphery:ignore
    public var maxPoints: Double

    public init(name: String, description: String, maxPoints: Double) {
        self.name = name
        self.description = description
        self.maxPoints = maxPoints
    }
}
