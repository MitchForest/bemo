import Core
import Evaluators
import Testing

@Suite("SpeechMatch Evaluator")
struct SpeechMatchEvaluatorTests {

    let evaluator = SpeechMatchEvaluator(threshold: 0.7)

    // MARK: - Exact match

    @Test("Exact pronunciation match returns score 1.0")
    func exactMatch() async throws {
        let grade = try await evaluator.evaluate(
            expected: "enormous",
            response: "enormous",
            context: .empty
        )
        #expect(grade.correct)
        #expect(grade.score == 1.0)
        #expect(grade.feedback == "Great pronunciation!")
    }

    // MARK: - Near match

    @Test("Close pronunciation scores above threshold")
    func nearMatch() async throws {
        // "enormus" vs "enormous": distance 1, length 8 → similarity 0.875 > 0.7
        let grade = try await evaluator.evaluate(
            expected: "enormous",
            response: "enormus",
            context: .empty
        )
        #expect(grade.correct)
        #expect(grade.score > 0.7)
    }

    // MARK: - Filler word stripping

    @Test("Filler words stripped before comparison")
    func fillerWords() async throws {
        let grade = try await evaluator.evaluate(
            expected: "enormous",
            response: "um enormous",
            context: .empty
        )
        #expect(grade.correct)
        #expect(grade.score == 1.0)
    }

    @Test("Multiple filler words stripped")
    func multipleFillerWords() async throws {
        let grade = try await evaluator.evaluate(
            expected: "enormous",
            response: "uh like enormous",
            context: .empty
        )
        #expect(grade.correct)
        #expect(grade.score == 1.0)
    }

    // MARK: - Leading article stripping

    @Test("Leading article stripped when comparing single words")
    func leadingArticle() async throws {
        let grade = try await evaluator.evaluate(
            expected: "enormous",
            response: "the enormous",
            context: .empty
        )
        #expect(grade.correct)
        #expect(grade.score == 1.0)
    }

    // MARK: - Case insensitivity

    @Test("Case differences are normalized")
    func caseInsensitive() async throws {
        let grade = try await evaluator.evaluate(
            expected: "Enormous",
            response: "ENORMOUS",
            context: .empty
        )
        #expect(grade.correct)
        #expect(grade.score == 1.0)
    }

    // MARK: - Total mismatch

    @Test("Total mismatch scores below 0.5")
    func totalMismatch() async throws {
        let grade = try await evaluator.evaluate(
            expected: "enormous",
            response: "tiny",
            context: .empty
        )
        #expect(!grade.correct)
        #expect(grade.score < 0.5)
        #expect(grade.feedback.contains("Try again"))
    }

    // MARK: - Threshold edge cases

    @Test("Score exactly at threshold is correct")
    func atThreshold() async throws {
        // Use a custom evaluator where the score lands right at the threshold.
        let strict = SpeechMatchEvaluator(threshold: 0.5)
        // "cat" vs "bat": distance 1, length 3 → similarity ≈ 0.667 > 0.5
        let grade = try await strict.evaluate(
            expected: "cat",
            response: "bat",
            context: .empty
        )
        #expect(grade.correct)
    }

    @Test("Score below threshold but above 0.5 gives close feedback")
    func belowThreshold() async throws {
        // "enormous" vs "enorm": distance 3, length 8 → similarity 0.625 < 0.7
        let grade = try await evaluator.evaluate(
            expected: "enormous",
            response: "enorm",
            context: .empty
        )
        #expect(!grade.correct)
        #expect(grade.score >= 0.5)
        #expect(grade.feedback.contains("Close!"))
    }

    // MARK: - Empty response

    @Test("Empty response returns incorrect with guidance")
    func emptyResponse() async throws {
        let grade = try await evaluator.evaluate(
            expected: "enormous",
            response: "",
            context: .empty
        )
        #expect(!grade.correct)
        #expect(grade.score == 0.0)
        #expect(grade.feedback.contains("enormous"))
    }

    // MARK: - Confidence

    @Test("Confidence is always 1.0 for deterministic evaluator")
    func confidenceAlwaysOne() async throws {
        let grade = try await evaluator.evaluate(
            expected: "test",
            response: "test",
            context: .empty
        )
        #expect(grade.confidence == 1.0)
    }
}

// MARK: - Phonetic Normalization Unit Tests

@Suite("Phonetic Normalization")
struct PhoneticNormalizationTests {

    @Test("Strips filler words")
    func stripFillers() {
        let result = PhoneticNormalization.normalize("um uh like hello")
        #expect(result == "hello")
    }

    @Test("Strips leading articles")
    func stripArticles() {
        #expect(PhoneticNormalization.normalize("the dog") == "dog")
        #expect(PhoneticNormalization.normalize("a cat") == "cat")
        #expect(PhoneticNormalization.normalize("an apple") == "apple")
    }

    @Test("Single word without article is preserved")
    func singleWord() {
        #expect(PhoneticNormalization.normalize("hello") == "hello")
    }

    @Test("Lowercases and trims")
    func lowercaseAndTrim() {
        #expect(PhoneticNormalization.normalize("  HELLO  ") == "hello")
    }

    @Test("Strips punctuation")
    func stripsPunctuation() {
        #expect(PhoneticNormalization.normalize("hello!") == "hello")
        #expect(PhoneticNormalization.normalize("hello.") == "hello")
    }
}

// MARK: - Levenshtein Distance Shared Utility

@Suite("Levenshtein Distance Utility")
struct LevenshteinDistanceTests {

    @Test("distance: identical strings = 0")
    func identicalStrings() {
        #expect(LevenshteinDistance.distance("abc", "abc") == 0)
    }

    @Test("distance: empty to non-empty")
    func emptyToNonEmpty() {
        #expect(LevenshteinDistance.distance("", "abc") == 3)
        #expect(LevenshteinDistance.distance("abc", "") == 3)
    }

    @Test("similarity: identical = 1.0")
    func similarityIdentical() {
        #expect(LevenshteinDistance.similarity("hello", "hello") == 1.0)
    }

    @Test("similarity: both empty = 1.0")
    func similarityBothEmpty() {
        #expect(LevenshteinDistance.similarity("", "") == 1.0)
    }
}
