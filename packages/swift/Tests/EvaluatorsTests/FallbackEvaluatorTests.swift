import Core
import Evaluators
import Testing

@Suite("Fallback Evaluator")
struct FallbackEvaluatorTests {

    // MARK: - Helpers

    /// An evaluator that always returns a fixed grade.
    private struct FixedEvaluator: EvaluatorProtocol, Sendable {
        let grade: Grade

        func evaluate(
            expected: String,
            response: String,
            context: EvaluationContext
        ) async throws(EvaluatorError) -> Grade {
            grade
        }
    }

    /// An evaluator that always throws.
    private struct ThrowingEvaluator: EvaluatorProtocol, Sendable {
        let error: EvaluatorError

        func evaluate(
            expected: String,
            response: String,
            context: EvaluationContext
        ) async throws(EvaluatorError) -> Grade {
            throw error
        }
    }

    // MARK: - First evaluator succeeds

    @Test("First evaluator with high confidence returns immediately")
    func firstSucceeds() async throws {
        let high = FixedEvaluator(grade: Grade(correct: true, score: 1.0, feedback: "Perfect!", confidence: 1.0))
        let fallback = FixedEvaluator(grade: Grade(correct: false, score: 0.0, feedback: "Fallback", confidence: 1.0))
        let chain = FallbackEvaluator(evaluators: [high, fallback])
        let grade = try await chain.evaluate(expected: "a", response: "a", context: .empty)
        #expect(grade.correct)
        #expect(grade.feedback == "Perfect!")
    }

    // MARK: - First throws, second succeeds

    @Test("First evaluator throws llmUnavailable, falls through to second")
    func firstThrowsSecondSucceeds() async throws {
        let throwing = ThrowingEvaluator(error: .llmUnavailable)
        let fallback = FixedEvaluator(grade: Grade(correct: true, score: 0.8, feedback: "Fuzzy match", confidence: 1.0))
        let chain = FallbackEvaluator(evaluators: [throwing, fallback])
        let grade = try await chain.evaluate(expected: "a", response: "a", context: .empty)
        #expect(grade.correct)
        #expect(grade.feedback == "Fuzzy match")
    }

    // MARK: - Low confidence falls through

    @Test("Low confidence evaluator falls through to next")
    func lowConfidenceFallsThrough() async throws {
        let lowConf = FixedEvaluator(grade: Grade(correct: false, score: 0.0, feedback: "Unsure", confidence: 0.3))
        let highConf = FixedEvaluator(grade: Grade(correct: true, score: 0.9, feedback: "Confident", confidence: 0.9))
        let chain = FallbackEvaluator(evaluators: [lowConf, highConf], confidenceThreshold: 0.6)
        let grade = try await chain.evaluate(expected: "a", response: "a", context: .empty)
        #expect(grade.correct)
        #expect(grade.feedback == "Confident")
    }

    // MARK: - All fail returns self-grade

    @Test("All evaluators fail returns self-grade sentinel")
    func allFail() async throws {
        let throwing1 = ThrowingEvaluator(error: .llmUnavailable)
        let throwing2 = ThrowingEvaluator(error: .llmTimeout)
        let chain = FallbackEvaluator(evaluators: [throwing1, throwing2])
        let grade = try await chain.evaluate(expected: "answer", response: "attempt", context: .empty)
        #expect(!grade.correct)
        #expect(grade.confidence == 0.0)
        #expect(grade.feedback.contains("answer"))
    }

    // MARK: - Empty evaluator list

    @Test("Empty evaluator list returns self-grade sentinel")
    func emptyList() async throws {
        let chain = FallbackEvaluator(evaluators: [])
        let grade = try await chain.evaluate(expected: "answer", response: "attempt", context: .empty)
        #expect(!grade.correct)
        #expect(grade.confidence == 0.0)
    }

    // MARK: - LLM timeout falls through

    @Test("LLM timeout falls through to next evaluator")
    func timeoutFallsThrough() async throws {
        let timeout = ThrowingEvaluator(error: .llmTimeout)
        let fallback = FixedEvaluator(grade: Grade(correct: true, score: 0.7, feedback: "OK", confidence: 1.0))
        let chain = FallbackEvaluator(evaluators: [timeout, fallback])
        let grade = try await chain.evaluate(expected: "a", response: "a", context: .empty)
        #expect(grade.correct)
        #expect(grade.feedback == "OK")
    }

    @Test("LLM failure falls through to next evaluator")
    func llmFailureFallsThrough() async throws {
        let failed = ThrowingEvaluator(error: .llmFailed("decoder blew up"))
        let fallback = FixedEvaluator(grade: Grade(correct: true, score: 0.8, feedback: "Recovered", confidence: 1.0))
        let chain = FallbackEvaluator(evaluators: [failed, fallback])
        let grade = try await chain.evaluate(expected: "a", response: "a", context: .empty)
        #expect(grade.correct)
        #expect(grade.feedback == "Recovered")
    }

    // MARK: - Mixed chain

    @Test("Mixed chain: throw -> low confidence -> high confidence")
    func mixedChain() async throws {
        let throwing = ThrowingEvaluator(error: .llmUnavailable)
        let lowConf = FixedEvaluator(grade: Grade(correct: false, score: 0.0, feedback: "Unsure", confidence: 0.2))
        let highConf = FixedEvaluator(grade: Grade(correct: true, score: 0.85, feedback: "Match!", confidence: 0.9))
        let chain = FallbackEvaluator(evaluators: [throwing, lowConf, highConf], confidenceThreshold: 0.6)
        let grade = try await chain.evaluate(expected: "a", response: "a", context: .empty)
        #expect(grade.correct)
        #expect(grade.feedback == "Match!")
    }
}
