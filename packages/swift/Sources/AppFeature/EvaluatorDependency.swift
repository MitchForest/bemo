import ComposableArchitecture
import Core
import Evaluators

/// TCA dependency for evaluating user responses against expected answers.
public struct EvaluatorClient: Sendable {
    /// Evaluate a response using the evaluator chain from the card template's config.
    public var evaluate: @Sendable (
        _ expected: String,
        _ response: String,
        _ context: EvaluationContext,
        _ config: EvaluatorConfig
    ) async throws -> Grade

    public init(
        evaluate: @escaping @Sendable (String, String, EvaluationContext, EvaluatorConfig) async throws -> Grade
    ) {
        self.evaluate = evaluate
    }
}

extension EvaluatorClient {
    /// Build the live implementation using the provided LLM client for LLM evaluators.
    static func live(llmClient: LLMClient) -> EvaluatorClient {
        EvaluatorClient { expected, response, context, config in
            let evaluator = FallbackEvaluator(
                evaluators: makeEvaluators(config: config, llmClient: llmClient)
            )
            return try await evaluator.evaluate(expected: expected, response: response, context: context)
        }
    }
}

private func makeEvaluators(
    config: EvaluatorConfig,
    llmClient: LLMClient
) -> [any EvaluatorProtocol] {
    config.evaluatorChain.compactMap { evaluatorType in
        switch evaluatorType {
        case .exactMatch:
            ExactMatchEvaluator()
        case .fuzzyMatch:
            FuzzyMatchEvaluator(threshold: config.fuzzyThreshold ?? 0.8)
        case .numericMatch:
            NumericMatchEvaluator()
        case .ocrMatch:
            // OCR preprocessing is handled by the calling feature.
            nil
        case .speechMatch:
            SpeechMatchEvaluator(threshold: config.fuzzyThreshold ?? 0.7)
        case .llmUsage:
            LLMUsageEvaluator(generate: llmClient.generate)
        case .llmSemantic:
            LLMSemanticEvaluator(generate: llmClient.generate)
        case .llmRubric:
            LLMRubricEvaluator(generate: llmClient.generate)
        case .selfGraded:
            SelfGradedEvaluator()
        }
    }
}

private struct SelfGradedEvaluator: EvaluatorProtocol, Sendable {
    func evaluate(
        expected: String,
        response: String,
        context: EvaluationContext
    ) async throws(EvaluatorError) -> Grade {
        let correct = response.lowercased() == "true"
        return Grade(
            correct: correct,
            score: correct ? 1.0 : 0.0,
            feedback: correct ? "Correct!" : "Keep practicing!",
            confidence: 1.0
        )
    }
}

// MARK: - TCA Dependency

private enum EvaluatorClientKey: DependencyKey {
    static var liveValue: EvaluatorClient {
        @Dependency(\.llmClient) var llmClient
        return .live(llmClient: llmClient)
    }

    static var testValue: EvaluatorClient {
        .live(llmClient: .unavailable)
    }
}

extension DependencyValues {
    public var evaluator: EvaluatorClient {
        get { self[EvaluatorClientKey.self] }
        set { self[EvaluatorClientKey.self] = newValue }
    }
}
