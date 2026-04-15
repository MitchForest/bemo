import Core
import Foundation

/// Grades whether a free-form response means the same thing as the expected answer.
///
/// Used for cards where the student might phrase the answer differently from the
/// canonical text. Takes an LLM generation closure at init.
public struct LLMSemanticEvaluator: EvaluatorProtocol, Sendable {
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
            return Grade(correct: false, score: 0.0, feedback: "Write an answer to continue.", confidence: 1.0)
        }

        let userPrompt = """
            Expected answer: \(expected)
            Student's answer: \(trimmed)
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
                feedback: "Couldn't evaluate your answer. The expected answer is '\(expected)'.",
                confidence: 0.0
            )
        }

        return Grade(
            correct: parsed.correct,
            score: min(max(parsed.score, 0.0), 1.0),
            feedback: parsed.feedback,
            confidence: 0.85
        )
    }

    static let systemPrompt = """
        You are a tutor. Grade whether the student's answer means the same thing \
        as the expected answer. Exact wording is not required — grade on meaning.

        Respond with JSON only:
        {"correct": true/false, "score": 0.0-1.0, "feedback": "one sentence"}

        Be generous with partial credit if the student captures the core meaning.
        """
}
