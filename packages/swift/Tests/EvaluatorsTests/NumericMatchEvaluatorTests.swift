import Core
import Evaluators
import Testing

@Suite("NumericMatch Evaluator")
struct NumericMatchEvaluatorTests {

    // MARK: - Exact integer match

    @Test("Integer exact match: '56' vs '56' → correct")
    func integerExactMatch() async throws {
        let evaluator = NumericMatchEvaluator()
        let grade = try await evaluator.evaluate(
            expected: "56", response: "56", context: .empty
        )
        #expect(grade.correct)
        #expect(grade.score == 1.0)
        #expect(grade.confidence == 1.0)
    }

    // MARK: - Decimal match

    @Test("Decimal match: '56.0' vs '56' → correct")
    func decimalMatch() async throws {
        let evaluator = NumericMatchEvaluator()
        let grade = try await evaluator.evaluate(
            expected: "56.0", response: "56", context: .empty
        )
        #expect(grade.correct)
        #expect(grade.score == 1.0)
    }

    // MARK: - Whitespace handling

    @Test("Whitespace handling: ' 56 ' vs '56' → correct")
    func whitespaceHandling() async throws {
        let evaluator = NumericMatchEvaluator()
        let grade = try await evaluator.evaluate(
            expected: " 56 ", response: "56", context: .empty
        )
        #expect(grade.correct)
    }

    // MARK: - Wrong answer

    @Test("Wrong answer: '55' vs '56' → incorrect, score 0.0")
    func wrongAnswer() async throws {
        let evaluator = NumericMatchEvaluator()
        let grade = try await evaluator.evaluate(
            expected: "56", response: "55", context: .empty
        )
        #expect(!grade.correct)
        #expect(grade.score == 0.0)
    }

    // MARK: - Tolerance: within range

    @Test("Tolerance within range: '56.3' vs '56' with tolerance 0.5 → correct")
    func toleranceWithinRange() async throws {
        let evaluator = NumericMatchEvaluator(tolerance: 0.5)
        let grade = try await evaluator.evaluate(
            expected: "56", response: "56.3", context: .empty
        )
        #expect(grade.correct)
        #expect(grade.score == 1.0)
    }

    // MARK: - Tolerance: exceeded

    @Test("Tolerance exceeded: '57' vs '56' with tolerance 0.5 → incorrect")
    func toleranceExceeded() async throws {
        let evaluator = NumericMatchEvaluator(tolerance: 0.5)
        let grade = try await evaluator.evaluate(
            expected: "56", response: "57", context: .empty
        )
        #expect(!grade.correct)
        #expect(grade.score == 0.0)
    }

    // MARK: - Non-numeric response

    @Test("Non-numeric response: 'abc' vs '56' → feedback about not a number")
    func nonNumericResponse() async throws {
        let evaluator = NumericMatchEvaluator()
        let grade = try await evaluator.evaluate(
            expected: "56", response: "abc", context: .empty
        )
        #expect(!grade.correct)
        #expect(grade.score == 0.0)
        #expect(grade.feedback.contains("doesn't look like a number"))
    }

    // MARK: - Empty response

    @Test("Empty response → incorrect")
    func emptyResponse() async throws {
        let evaluator = NumericMatchEvaluator()
        let grade = try await evaluator.evaluate(
            expected: "56", response: "", context: .empty
        )
        #expect(!grade.correct)
        #expect(grade.score == 0.0)
    }

    // MARK: - Negative numbers

    @Test("Negative numbers: '-5' vs '-5' → correct")
    func negativeNumbers() async throws {
        let evaluator = NumericMatchEvaluator()
        let grade = try await evaluator.evaluate(
            expected: "-5", response: "-5", context: .empty
        )
        #expect(grade.correct)
        #expect(grade.score == 1.0)
    }

    // MARK: - Invalid expected

    @Test("Invalid expected: non-numeric expected → 'Unable to evaluate'")
    func invalidExpected() async throws {
        let evaluator = NumericMatchEvaluator()
        let grade = try await evaluator.evaluate(
            expected: "abc", response: "56", context: .empty
        )
        #expect(!grade.correct)
        #expect(grade.feedback == "Unable to evaluate.")
    }

    // MARK: - Sendable conformance

    @Test("NumericMatchEvaluator is Sendable")
    func sendable() {
        let evaluator = NumericMatchEvaluator(tolerance: 0.1)
        let _: any Sendable = evaluator
        #expect(evaluator.tolerance == 0.1)
    }

    @Test("Negative tolerance clamps to zero")
    func negativeToleranceClamps() {
        let evaluator = NumericMatchEvaluator(tolerance: -5)
        #expect(evaluator.tolerance == 0.0)
    }
}
