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

@Suite("LLMUsage Evaluator")
struct LLMUsageEvaluatorTests {

    // MARK: - Helpers

    private func makeEvaluator(
        returning json: String
    ) -> LLMUsageEvaluator {
        LLMUsageEvaluator { _, _ in json }
    }

    private func makeThrowingEvaluator() -> LLMUsageEvaluator {
        LLMUsageEvaluator { _, _ in throw EvaluatorError.llmUnavailable }
    }

    private var context: EvaluationContext {
        EvaluationContext(
            targetTerm: "enormous",
            metadata: ["definition": "Extremely large in size or amount"]
        )
    }

    // MARK: - Correct usage

    @Test("Correct word usage returns high score")
    func correctUsage() async throws {
        let json = """
            {"correct": true, "score": 0.95, "feedback": "Great use of 'enormous'!"}
            """
        let evaluator = makeEvaluator(returning: json)
        let grade = try await evaluator.evaluate(
            expected: "enormous",
            response: "The enormous elephant trumpeted loudly.",
            context: context
        )
        #expect(grade.correct)
        #expect(grade.score >= 0.8)
        #expect(grade.confidence == 0.9)
    }

    // MARK: - Partial usage

    @Test("Awkward but semantically correct usage returns mid score")
    func partialUsage() async throws {
        let json = """
            {"correct": true, "score": 0.65, "feedback": "You used the word, but the sentence is a bit awkward."}
            """
        let evaluator = makeEvaluator(returning: json)
        let grade = try await evaluator.evaluate(
            expected: "enormous",
            response: "It was enormous the cake.",
            context: context
        )
        #expect(grade.correct)
        #expect(grade.score >= 0.4)
        #expect(grade.score <= 0.8)
    }

    // MARK: - Word not present (no LLM call)

    @Test("Word not present in sentence returns 0 without calling LLM")
    func wordNotPresent() async throws {
        let tracker = CallTracker()
        let evaluator = LLMUsageEvaluator { _, _ in
            await tracker.markCalled()
            return "{}"
        }
        let grade = try await evaluator.evaluate(
            expected: "enormous",
            response: "The cat sat on the mat.",
            context: context
        )
        #expect(!grade.correct)
        #expect(grade.score == 0.0)
        #expect(grade.confidence == 1.0)
        #expect(grade.feedback.contains("enormous"))
        #expect(!(await tracker.wasCalled()))
    }

    // MARK: - Incorrect usage

    @Test("Word present but misused returns low score")
    func incorrectUsage() async throws {
        let json = """
            {"correct": false, "score": 0.2, "feedback": "The word is present but used incorrectly."}
            """
        let evaluator = makeEvaluator(returning: json)
        let grade = try await evaluator.evaluate(
            expected: "enormous",
            response: "I enormous my homework yesterday.",
            context: context
        )
        #expect(!grade.correct)
        #expect(grade.score < 0.4)
    }

    // MARK: - Malformed LLM response

    @Test("Malformed JSON returns zero-confidence fallback grade")
    func malformedResponse() async throws {
        let evaluator = makeEvaluator(returning: "I can't grade this sorry")
        let grade = try await evaluator.evaluate(
            expected: "enormous",
            response: "The enormous building collapsed.",
            context: context
        )
        #expect(!grade.correct)
        #expect(grade.score == 0.0)
        #expect(grade.confidence == 0.0)
    }

    // MARK: - LLM unavailable

    @Test("LLM unavailable throws llmUnavailable")
    func llmUnavailable() async {
        let evaluator = makeThrowingEvaluator()
        do {
            _ = try await evaluator.evaluate(
                expected: "enormous",
                response: "The enormous cat is fluffy.",
                context: context
            )
            Issue.record("Expected llmUnavailable error")
        } catch {
            #expect(error == EvaluatorError.llmUnavailable)
        }
    }

    // MARK: - Empty response

    @Test("Empty response returns score 0 without LLM call")
    func emptyResponse() async throws {
        let tracker = CallTracker()
        let evaluator = LLMUsageEvaluator { _, _ in
            await tracker.markCalled()
            return "{}"
        }
        let grade = try await evaluator.evaluate(
            expected: "enormous",
            response: "",
            context: context
        )
        #expect(!grade.correct)
        #expect(grade.score == 0.0)
        #expect(!(await tracker.wasCalled()))
    }

    // MARK: - Case-insensitive word detection

    @Test("Case-insensitive word detection: 'Enormous' still detected")
    func caseInsensitiveDetection() async throws {
        let json = """
            {"correct": true, "score": 0.9, "feedback": "Good usage!"}
            """
        let evaluator = makeEvaluator(returning: json)
        let grade = try await evaluator.evaluate(
            expected: "enormous",
            response: "Enormous waves crashed on the shore.",
            context: context
        )
        #expect(grade.correct)
        #expect(grade.score >= 0.8)
    }

    // MARK: - JSON in markdown fences

    @Test("JSON wrapped in markdown fences is parsed correctly")
    func markdownFences() async throws {
        let json = """
            ```json
            {"correct": true, "score": 0.85, "feedback": "Well done!"}
            ```
            """
        let evaluator = makeEvaluator(returning: json)
        let grade = try await evaluator.evaluate(
            expected: "enormous",
            response: "The enormous mountain was beautiful.",
            context: context
        )
        #expect(grade.correct)
        #expect(grade.score == 0.85)
    }

    // MARK: - Score clamping

    @Test("Score above 1.0 is clamped to 1.0")
    func scoreClamping() async throws {
        let json = """
            {"correct": true, "score": 1.5, "feedback": "Perfect!"}
            """
        let evaluator = makeEvaluator(returning: json)
        let grade = try await evaluator.evaluate(
            expected: "enormous",
            response: "The enormous fish swam away.",
            context: context
        )
        #expect(grade.score == 1.0)
    }
}
