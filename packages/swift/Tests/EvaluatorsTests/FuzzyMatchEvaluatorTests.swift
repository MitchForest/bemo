import Core
import Evaluators
import Testing

@Suite("FuzzyMatch Evaluator")
struct FuzzyMatchEvaluatorTests {

    // MARK: - Levenshtein Distance

    @Test("levenshteinDistance: kitten → sitting = 3")
    func kittenSitting() {
        let distance = FuzzyMatchEvaluator.levenshteinDistance("kitten", "sitting")
        #expect(distance == 3)
    }

    @Test("levenshteinDistance: empty strings = 0")
    func emptyStrings() {
        #expect(FuzzyMatchEvaluator.levenshteinDistance("", "") == 0)
    }

    @Test("levenshteinDistance: one empty string returns other's length")
    func oneEmpty() {
        #expect(FuzzyMatchEvaluator.levenshteinDistance("abc", "") == 3)
        #expect(FuzzyMatchEvaluator.levenshteinDistance("", "xyz") == 3)
    }

    // MARK: - Similarity

    @Test("similarity: kitten vs sitting ≈ 0.571")
    func similarityKittenSitting() {
        let score = FuzzyMatchEvaluator.similarity("kitten", "sitting")
        #expect(abs(score - (1.0 - 3.0 / 7.0)) < 0.001)
    }

    @Test("similarity: identical strings = 1.0")
    func similarityIdentical() {
        #expect(FuzzyMatchEvaluator.similarity("hello", "hello") == 1.0)
    }

    @Test("similarity: both empty = 1.0")
    func similarityBothEmpty() {
        #expect(FuzzyMatchEvaluator.similarity("", "") == 1.0)
    }

    // MARK: - Evaluate: Exact match

    @Test("Exact match after normalization → score 1.0, correct")
    func exactMatchAfterNormalization() async throws {
        let evaluator = FuzzyMatchEvaluator(threshold: 0.8)
        let grade = try await evaluator.evaluate(
            expected: "enormous",
            response: "enormous",
            context: .empty
        )
        #expect(grade.correct)
        #expect(grade.score == 1.0)
        #expect(grade.confidence == 1.0)
    }

    // MARK: - Evaluate: Case insensitivity

    @Test("Case insensitive: 'Paris' vs 'paris' → score 1.0")
    func caseInsensitive() async throws {
        let evaluator = FuzzyMatchEvaluator(threshold: 0.8)
        let grade = try await evaluator.evaluate(
            expected: "Paris",
            response: "paris",
            context: .empty
        )
        #expect(grade.correct)
        #expect(grade.score == 1.0)
    }

    // MARK: - Evaluate: Near miss above threshold

    @Test("Near miss above threshold: 'definately' vs 'definitely' → correct with partial score")
    func nearMissAboveThreshold() async throws {
        let evaluator = FuzzyMatchEvaluator(threshold: 0.8)
        let grade = try await evaluator.evaluate(
            expected: "definitely",
            response: "definately",
            context: .empty
        )
        // distance 1, length 10 → similarity 0.9
        #expect(grade.correct)
        #expect(grade.score > 0.8)
        #expect(grade.score < 1.0)
    }

    // MARK: - Evaluate: Near miss below threshold

    @Test("Near miss below threshold → incorrect with partial score and feedback")
    func nearMissBelowThreshold() async throws {
        let evaluator = FuzzyMatchEvaluator(threshold: 0.8)
        let grade = try await evaluator.evaluate(
            expected: "enormous",
            response: "enrms",
            context: .empty
        )
        #expect(!grade.correct)
        #expect(grade.score > 0.0)
        #expect(grade.score < 0.8)
        #expect(grade.feedback.contains("enrms"))
        #expect(grade.feedback.contains("enormous"))
    }

    // MARK: - Evaluate: Total mismatch

    @Test("Total mismatch → score 0.0, incorrect")
    func totalMismatch() async throws {
        let evaluator = FuzzyMatchEvaluator(threshold: 0.8)
        let grade = try await evaluator.evaluate(
            expected: "enormous",
            response: "xyz",
            context: .empty
        )
        #expect(!grade.correct)
        #expect(grade.score < 0.8)
    }

    // MARK: - Evaluate: Empty response

    @Test("Empty response → score 0.0, incorrect")
    func emptyResponse() async throws {
        let evaluator = FuzzyMatchEvaluator(threshold: 0.8)
        let grade = try await evaluator.evaluate(
            expected: "enormous",
            response: "",
            context: .empty
        )
        #expect(!grade.correct)
        #expect(grade.score == 0.0)
        #expect(grade.feedback.contains("enormous"))
    }

    // MARK: - Evaluate: Both empty

    @Test("Both empty → score 1.0, correct")
    func bothEmpty() async throws {
        let evaluator = FuzzyMatchEvaluator(threshold: 0.8)
        let grade = try await evaluator.evaluate(
            expected: "",
            response: "",
            context: .empty
        )
        #expect(grade.correct)
        #expect(grade.score == 1.0)
    }

    // MARK: - Evaluate: Whitespace normalization

    @Test("Whitespace normalization applied before comparison")
    func whitespaceNormalization() async throws {
        let evaluator = FuzzyMatchEvaluator(threshold: 0.8)
        let grade = try await evaluator.evaluate(
            expected: "hello world",
            response: "  hello   world  ",
            context: .empty
        )
        #expect(grade.correct)
        #expect(grade.score == 1.0)
    }

    // MARK: - Evaluate: Threshold edge case

    @Test("Score exactly at threshold → correct")
    func thresholdEdgeCase() async throws {
        // "ab" vs "ac" → distance 1, length 2 → similarity 0.5
        let evaluator = FuzzyMatchEvaluator(threshold: 0.5)
        let grade = try await evaluator.evaluate(
            expected: "ab",
            response: "ac",
            context: .empty
        )
        #expect(grade.correct)
        #expect(abs(grade.score - 0.5) < 0.001)
    }

    // MARK: - Sendable conformance

    @Test("FuzzyMatchEvaluator is Sendable")
    func sendable() {
        let evaluator = FuzzyMatchEvaluator(threshold: 0.6)
        let _: any Sendable = evaluator
        #expect(evaluator.threshold == 0.6)
    }

    @Test("Threshold clamps into 0...1")
    func thresholdClamps() {
        #expect(FuzzyMatchEvaluator(threshold: -1).threshold == 0.0)
        #expect(FuzzyMatchEvaluator(threshold: 2).threshold == 1.0)
    }
}
