import Core
import Evaluators
import Foundation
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

@Suite("LLMRubric Evaluator")
struct LLMRubricEvaluatorTests {

    // MARK: - Helpers

    private func makeEvaluator(
        returning json: String
    ) -> LLMRubricEvaluator {
        LLMRubricEvaluator { _, _ in json }
    }

    private func rubricMetadata() -> [String: String] {
        let criteria = [
            RubricCriterion(name: "Accuracy", description: "Is the answer correct?", maxPoints: 1.0),
            RubricCriterion(name: "Completeness", description: "Does it cover the topic?", maxPoints: 1.0),
            RubricCriterion(name: "Clarity", description: "Is it clearly written?", maxPoints: 1.0)
        ]
        guard let data = try? JSONEncoder().encode(criteria),
              let json = String(data: data, encoding: .utf8) else {
            return [:]
        }
        return ["rubric": json]
    }

    // MARK: - Multi-criteria grading

    @Test("Multi-criteria grading returns averaged score")
    func multiCriteriaGrading() async throws {
        let json = """
            {
                "criteria": [
                    {"name": "Accuracy", "score": 0.9, "feedback": "Mostly accurate."},
                    {"name": "Completeness", "score": 0.7, "feedback": "Could be more thorough."},
                    {"name": "Clarity", "score": 0.8, "feedback": "Clear writing."}
                ],
                "overall_score": 0.8,
                "overall_feedback": "Good effort overall."
            }
            """
        let evaluator = makeEvaluator(returning: json)
        let context = EvaluationContext(metadata: rubricMetadata())
        let grade = try await evaluator.evaluate(
            expected: "The answer",
            response: "A solid attempt at the answer",
            context: context
        )
        #expect(grade.correct)
        #expect(grade.score == 0.8)
        #expect(grade.feedback.contains("Accuracy"))
        #expect(grade.feedback.contains("Completeness"))
    }

    // MARK: - Missing rubric falls back to default

    @Test("Missing rubric metadata uses default criteria")
    func missingRubricFallback() async throws {
        let json = """
            {
                "criteria": [
                    {"name": "Correctness", "score": 0.7, "feedback": "OK."},
                    {"name": "Completeness", "score": 0.5, "feedback": "Incomplete."}
                ],
                "overall_score": 0.6,
                "overall_feedback": "Needs improvement."
            }
            """
        let evaluator = makeEvaluator(returning: json)
        // No rubric in metadata — should use default criteria
        let grade = try await evaluator.evaluate(
            expected: "Expected",
            response: "Some response",
            context: .empty
        )
        #expect(grade.correct)
        #expect(grade.score == 0.6)
    }

    // MARK: - Partial scoring

    @Test("Score below 0.6 marks as incorrect")
    func partialScoring() async throws {
        let json = """
            {
                "criteria": [{"name": "Accuracy", "score": 0.3, "feedback": "Incorrect."}],
                "overall_score": 0.3,
                "overall_feedback": "Not quite right."
            }
            """
        let evaluator = makeEvaluator(returning: json)
        let grade = try await evaluator.evaluate(
            expected: "Expected",
            response: "Wrong answer",
            context: .empty
        )
        #expect(!grade.correct)
        #expect(grade.score == 0.3)
    }

    // MARK: - LLM unavailable

    @Test("LLM unavailable throws llmUnavailable")
    func llmUnavailable() async {
        let evaluator = LLMRubricEvaluator { _, _ in throw EvaluatorError.llmUnavailable }
        do {
            _ = try await evaluator.evaluate(
                expected: "Expected",
                response: "Response",
                context: .empty
            )
            Issue.record("Expected llmUnavailable error")
        } catch {
            #expect(error == EvaluatorError.llmUnavailable)
        }
    }

    // MARK: - Malformed response

    @Test("Malformed LLM output returns zero-confidence fallback")
    func malformedResponse() async throws {
        let evaluator = makeEvaluator(returning: "totally not json")
        let grade = try await evaluator.evaluate(
            expected: "Expected",
            response: "Some answer",
            context: .empty
        )
        #expect(grade.confidence == 0.0)
        #expect(!grade.correct)
    }

    // MARK: - Empty response

    @Test("Empty response returns score 0 without LLM call")
    func emptyResponse() async throws {
        let tracker = CallTracker()
        let evaluator = LLMRubricEvaluator { _, _ in
            await tracker.markCalled()
            return "{}"
        }
        let grade = try await evaluator.evaluate(
            expected: "Expected",
            response: "",
            context: .empty
        )
        #expect(!grade.correct)
        #expect(grade.score == 0.0)
        #expect(!(await tracker.wasCalled()))
    }

    // MARK: - Score clamping

    @Test("Score above 1.0 is clamped to 1.0")
    func scoreClamping() async throws {
        let json = """
            {
                "criteria": [],
                "overall_score": 1.5,
                "overall_feedback": "Perfect!"
            }
            """
        let evaluator = makeEvaluator(returning: json)
        let grade = try await evaluator.evaluate(
            expected: "Expected",
            response: "Perfect answer",
            context: .empty
        )
        #expect(grade.score == 1.0)
    }
}
