import Core
import Foundation

/// Grades open-ended compose responses against a configurable multi-criteria rubric.
///
/// Reads rubric criteria from `EvaluationContext.metadata["rubric"]` (JSON-encoded
/// `[RubricCriterion]`). Falls back to a generic correctness+completeness rubric
/// when no rubric metadata is present.
public struct LLMRubricEvaluator: EvaluatorProtocol, Sendable {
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
            return Grade(correct: false, score: 0.0, feedback: "Write a response to continue.", confidence: 1.0)
        }

        let criteria = decodeCriteria(from: context.metadata["rubric"])
        let criteriaJSON: String
        do {
            let data = try JSONEncoder().encode(criteria)
            criteriaJSON = String(data: data, encoding: .utf8) ?? "[]"
        } catch {
            criteriaJSON = "[]"
        }

        let systemPrompt = Self.buildSystemPrompt(criteriaJSON: criteriaJSON)
        let userPrompt = """
            Expected answer: \(expected)
            Student's response: \(trimmed)
            """

        let llmOutput: String
        do {
            llmOutput = try await generate(systemPrompt, userPrompt)
        } catch {
            throw .llmUnavailable
        }

        guard let parsed = LLMResponseParser.parseRubricResponse(llmOutput) else {
            return Grade(
                correct: false,
                score: 0.0,
                feedback: "Couldn't evaluate your answer. The expected answer is '\(expected)'.",
                confidence: 0.0
            )
        }

        let score = min(max(parsed.overall_score, 0.0), 1.0)
        let feedback = buildFeedback(from: parsed, overallFeedback: parsed.overall_feedback)

        return Grade(
            correct: score >= 0.6,
            score: score,
            feedback: feedback,
            confidence: 0.85
        )
    }

    // MARK: - Private

    private func decodeCriteria(from json: String?) -> [RubricCriterion] {
        guard let json, let data = json.data(using: .utf8),
              let criteria = try? JSONDecoder().decode([RubricCriterion].self, from: data),
              !criteria.isEmpty else {
            return Self.defaultCriteria
        }
        return criteria
    }

    private func buildFeedback(
        from parsed: LLMResponseParser.RubricResponse,
        overallFeedback: String
    ) -> String {
        var parts: [String] = []
        for criterion in parsed.criteria {
            let scorePercent = Int(criterion.score * 100)
            parts.append("\(criterion.name) (\(scorePercent)%): \(criterion.feedback)")
        }
        if !overallFeedback.isEmpty {
            parts.append(overallFeedback)
        }
        return parts.joined(separator: "\n")
    }

    static func buildSystemPrompt(criteriaJSON: String) -> String {
        """
        You are a tutor grading a student's response against a rubric. \
        Grade each criterion separately, then give an overall score.

        Rubric:
        \(criteriaJSON)

        Respond with JSON only:
        {"criteria": [{"name": "...", "score": 0.0-1.0, "feedback": "..."}], \
        "overall_score": 0.0-1.0, "overall_feedback": "one sentence"}
        """
    }

    static let defaultCriteria: [RubricCriterion] = [
        RubricCriterion(name: "Correctness", description: "Is the answer factually correct?", maxPoints: 1.0),
        RubricCriterion(
            name: "Completeness",
            description: "Does the answer address the full question?",
            maxPoints: 1.0
        )
    ]
}
