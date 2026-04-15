import Core
import Evaluators
import Testing

private actor CallTracker {
    var called = false

    func markCalled() {
        called = true
    }

    func wasCalled() -> Bool {
        called
    }
}

@Suite("LLMSemantic Evaluator")
struct LLMSemanticEvaluatorTests {

    // MARK: - Helpers

    private func makeEvaluator(
        returning json: String
    ) -> LLMSemanticEvaluator {
        LLMSemanticEvaluator { _, _ in json }
    }

    // MARK: - Semantic match

    @Test("Correct semantic match returns high score")
    func semanticMatch() async throws {
        let json = """
            {"correct": true, "score": 0.9, "feedback": "Your answer captures the correct meaning."}
            """
        let evaluator = makeEvaluator(returning: json)
        let grade = try await evaluator.evaluate(
            expected: "Extremely large in size or amount",
            response: "Very big, huge in size",
            context: .empty
        )
        #expect(grade.correct)
        #expect(grade.score >= 0.8)
        #expect(grade.confidence == 0.85)
    }

    // MARK: - Wrong answer

    @Test("Wrong answer returns low score")
    func wrongAnswer() async throws {
        let json = """
            {"correct": false, "score": 0.1, "feedback": "This doesn't match the expected meaning."}
            """
        let evaluator = makeEvaluator(returning: json)
        let grade = try await evaluator.evaluate(
            expected: "Extremely large in size or amount",
            response: "Very small and tiny",
            context: .empty
        )
        #expect(!grade.correct)
        #expect(grade.score < 0.3)
    }

    // MARK: - Empty response

    @Test("Empty response returns score 0 without LLM call")
    func emptyResponse() async throws {
        let tracker = CallTracker()
        let evaluator = LLMSemanticEvaluator { _, _ in
            await tracker.markCalled()
            return "{}"
        }
        let grade = try await evaluator.evaluate(
            expected: "big",
            response: "  ",
            context: .empty
        )
        #expect(!grade.correct)
        #expect(grade.score == 0.0)
        #expect(!(await tracker.wasCalled()))
    }

    // MARK: - Malformed response

    @Test("Malformed LLM output returns zero-confidence fallback")
    func malformedResponse() async throws {
        let evaluator = makeEvaluator(returning: "not json at all")
        let grade = try await evaluator.evaluate(
            expected: "big",
            response: "huge",
            context: .empty
        )
        #expect(grade.confidence == 0.0)
    }

    // MARK: - LLM unavailable

    @Test("LLM unavailable throws llmUnavailable")
    func llmUnavailable() async {
        let evaluator = LLMSemanticEvaluator { _, _ in throw EvaluatorError.llmUnavailable }
        do {
            _ = try await evaluator.evaluate(
                expected: "big",
                response: "large",
                context: .empty
            )
            Issue.record("Expected llmUnavailable error")
        } catch {
            #expect(error == EvaluatorError.llmUnavailable)
        }
    }

    // MARK: - Partial credit

    @Test("Partial credit for close-but-incomplete answer")
    func partialCredit() async throws {
        let json = """
            {"correct": true, "score": 0.6, "feedback": "Partially correct, but missing key details."}
            """
        let evaluator = makeEvaluator(returning: json)
        let grade = try await evaluator.evaluate(
            expected: "The mitochondria is the powerhouse of the cell",
            response: "It makes energy for the cell",
            context: .empty
        )
        #expect(grade.correct)
        #expect(grade.score >= 0.5)
        #expect(grade.score <= 0.7)
    }
}
