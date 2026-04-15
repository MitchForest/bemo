import Core
import Evaluators
import Testing

@Suite("ExactMatch Evaluator")
struct ExactMatchEvaluatorTests {
    let evaluator = ExactMatchEvaluator()
    let evaluatorWithPunctuation = ExactMatchEvaluator(stripPunctuation: true)

    @Test("Exact match returns correct grade")
    func exactMatch() async throws {
        let grade = try await evaluator.evaluate(
            expected: "Paris", response: "Paris", context: .empty
        )
        #expect(grade.correct)
        #expect(grade.score == 1.0)
        #expect(grade.confidence == 1.0)
    }

    @Test("Case insensitive match")
    func caseInsensitive() async throws {
        let grade = try await evaluator.evaluate(
            expected: "Paris", response: "paris", context: .empty
        )
        #expect(grade.correct)
        #expect(grade.score == 1.0)
    }

    @Test("Leading and trailing whitespace ignored")
    func whitespaceHandling() async throws {
        let grade = try await evaluator.evaluate(
            expected: "Paris", response: "  Paris  ", context: .empty
        )
        #expect(grade.correct)
    }

    @Test("Internal whitespace collapsed")
    func internalWhitespace() async throws {
        let grade = try await evaluator.evaluate(
            expected: "New York", response: "New  York", context: .empty
        )
        #expect(grade.correct)
    }

    @Test("Wrong answer returns incorrect grade")
    func wrongAnswer() async throws {
        let grade = try await evaluator.evaluate(
            expected: "Paris", response: "London", context: .empty
        )
        #expect(!grade.correct)
        #expect(grade.score == 0.0)
        #expect(grade.feedback.contains("Paris"))
    }

    @Test("Empty response returns incorrect grade")
    func emptyResponse() async throws {
        let grade = try await evaluator.evaluate(
            expected: "Paris", response: "", context: .empty
        )
        #expect(!grade.correct)
        #expect(grade.score == 0.0)
    }

    @Test("Punctuation kept when stripping disabled")
    func punctuationKept() async throws {
        let grade = try await evaluator.evaluate(
            expected: "don't", response: "dont", context: .empty
        )
        #expect(!grade.correct, "Without punctuation stripping, 'don't' != 'dont'")
    }

    @Test("Punctuation stripped when enabled")
    func punctuationStripped() async throws {
        let grade = try await evaluatorWithPunctuation.evaluate(
            expected: "don't", response: "dont", context: .empty
        )
        #expect(grade.correct, "With punctuation stripping, 'don't' should match 'dont'")
    }

    @Test("Mixed case and whitespace combined")
    func mixedNormalization() async throws {
        let grade = try await evaluator.evaluate(
            expected: "United States", response: "  united   states  ", context: .empty
        )
        #expect(grade.correct)
    }

    @Test("Numeric strings match")
    func numericStrings() async throws {
        let grade = try await evaluator.evaluate(
            expected: "42", response: "42", context: .empty
        )
        #expect(grade.correct)
    }
}

@Suite("String Normalization")
struct StringNormalizationTests {
    @Test("Default normalization: trim, collapse, lowercase")
    func defaultNormalization() {
        let result = StringNormalization.normalize("  Hello   World  ")
        #expect(result == "hello world")
    }

    @Test("Strip punctuation removes punctuation characters")
    func stripPunctuation() {
        let result = StringNormalization.normalize("don't stop!", options: .withPunctuationStripped)
        #expect(result == "dont stop")
    }

    @Test("Empty string stays empty")
    func emptyString() {
        let result = StringNormalization.normalize("")
        #expect(result.isEmpty)
    }
}
