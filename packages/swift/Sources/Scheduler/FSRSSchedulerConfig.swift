import Foundation

/// Configuration for the FSRS scheduler: algorithm parameters plus scheduling policy.
public struct FSRSSchedulerConfig: Sendable, Equatable {
    /// FSRS algorithm parameters (weights, retention, max interval).
    public var parameters: FSRSParameters

    /// Short learning steps for new cards (in seconds). Default: [60, 600] (1min, 10min).
    public var learningSteps: [TimeInterval]

    /// Short relearning steps for lapsed cards (in seconds). Default: [600] (10min).
    public var relearningSteps: [TimeInterval]

    public init(
        parameters: FSRSParameters = .default,
        learningSteps: [TimeInterval] = [60, 600],
        relearningSteps: [TimeInterval] = [600]
    ) {
        self.parameters = parameters
        self.learningSteps = learningSteps
        self.relearningSteps = relearningSteps
    }

    public static let `default` = Self()
}
