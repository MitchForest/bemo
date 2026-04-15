import Core
import Foundation

/// Grades whether a composed sentence correctly uses a target word.
///
/// Wired to the `vocabCompose` ("Use in a Sentence") card template.
/// Takes an LLM generation closure at init — prompt construction and response
/// parsing are pure domain logic; the actual model call is injected.
public struct LLMUsageEvaluator: EvaluatorProtocol, Sendable {
    private let generate: @Sendable (String, String) async throws -> String

    public init(generate: @escaping @Sendable (String, String) async throws -> String) {
        self.generate = generate
    }

    public func evaluate(
        expected: String,
        response: String,
        context: EvaluationContext
    ) async throws(EvaluatorError) -> Grade {
        let trimmed = response.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return Grade(correct: false, score: 0.0, feedback: "Write a sentence to continue.", confidence: 1.0)
        }

        let targetWord = context.targetTerm.isEmpty ? expected : context.targetTerm

        // Fast path: if the word isn't even present, no need to call the LLM.
        if !containsWord(trimmed, word: targetWord) {
            return Grade(
                correct: false,
                score: 0.0,
                feedback: "Your sentence doesn't include the word '\(targetWord)'. Try using it in a sentence.",
                confidence: 1.0
            )
        }

        let definition = context.metadata["definition"] ?? expected
        let userPrompt = """
            Target word: \(targetWord)
            Definition: \(definition)
            Student's sentence: \(trimmed)
            """

        let llmOutput: String
        do {
            llmOutput = try await generate(Self.systemPrompt, userPrompt)
        } catch {
            throw .llmUnavailable
        }

        guard let parsed = LLMResponseParser.parseGradingResponse(llmOutput) else {
            return Grade(
                correct: false,
                score: 0.0,
                feedback: "Couldn't evaluate your answer. The expected word is '\(targetWord)'.",
                confidence: 0.0
            )
        }

        return Grade(
            correct: parsed.correct,
            score: min(max(parsed.score, 0.0), 1.0),
            feedback: parsed.feedback,
            confidence: 0.9
        )
    }

    // MARK: - Private

    private func containsWord(_ text: String, word: String) -> Bool {
        text.range(of: word, options: [.caseInsensitive, .diacriticInsensitive]) != nil
    }

    static let systemPrompt = """
        You are a vocabulary tutor. Grade whether the student correctly used the \
        target word in their sentence.

        Evaluate:
        1. The target word appears in the sentence
        2. The word is used with its correct meaning
        3. The sentence is grammatically reasonable

        Respond with JSON only:
        {"correct": true/false, "score": 0.0-1.0, "feedback": "one sentence"}

        Score guide: 0.9-1.0 = perfect usage, 0.6-0.8 = correct meaning but awkward, \
        0.3-0.5 = present but misused, 0.0 = not present or completely wrong. \
        Be encouraging.
        """
}
