import Foundation

/// Robust JSON parsing for LLM text output.
///
/// Foundation Models on-device may wrap JSON in markdown fences or produce
/// slightly malformed output. This parser tries multiple strategies before
/// giving up.
enum LLMResponseParser {

    /// Standard grading response shape from all LLM evaluators.
    struct GradingResponse: Decodable, Sendable {
        var correct: Bool
        var score: Double
        var feedback: String
    }

    /// Rubric grading response with per-criterion breakdown.
    struct RubricResponse: Decodable, Sendable {
        var criteria: [CriterionResult]
        // swiftlint:disable:next identifier_name
        var overall_score: Double
        // swiftlint:disable:next identifier_name
        var overall_feedback: String

        struct CriterionResult: Decodable, Sendable {
            var name: String
            var score: Double
            var feedback: String
        }
    }

    /// Parse a standard grading response from LLM text output.
    ///
    /// Tries: strict JSON decode -> strip markdown fences -> regex extraction.
    /// Returns `nil` if all strategies fail.
    static func parseGradingResponse(_ text: String) -> GradingResponse? {
        if let result = decodeJSON(GradingResponse.self, from: text) {
            return result
        }
        if let stripped = stripMarkdownFences(text),
           let result = decodeJSON(GradingResponse.self, from: stripped) {
            return result
        }
        if let extracted = extractJSONObject(from: text),
           let result = decodeJSON(GradingResponse.self, from: extracted) {
            return result
        }
        return nil
    }

    /// Parse a rubric grading response from LLM text output.
    static func parseRubricResponse(_ text: String) -> RubricResponse? {
        if let result = decodeJSON(RubricResponse.self, from: text) {
            return result
        }
        if let stripped = stripMarkdownFences(text),
           let result = decodeJSON(RubricResponse.self, from: stripped) {
            return result
        }
        if let extracted = extractJSONObject(from: text),
           let result = decodeJSON(RubricResponse.self, from: extracted) {
            return result
        }
        return nil
    }

    // MARK: - Private

    private static func decodeJSON<T: Decodable>(_ type: T.Type, from text: String) -> T? {
        guard let data = text.data(using: .utf8) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }

    /// Strip ```json ... ``` markdown fences.
    private static func stripMarkdownFences(_ text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.hasPrefix("```") else { return nil }

        var lines = trimmed.components(separatedBy: .newlines)
        // Remove opening fence (```json or ```)
        if !lines.isEmpty { lines.removeFirst() }
        // Remove closing fence
        if let last = lines.last, last.trimmingCharacters(in: .whitespaces).hasPrefix("```") {
            lines.removeLast()
        }
        let inner = lines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        return inner.isEmpty ? nil : inner
    }

    /// Find the first JSON object `{...}` in the text.
    private static func extractJSONObject(from text: String) -> String? {
        guard let openBrace = text.firstIndex(of: "{"),
              let closeBrace = text.lastIndex(of: "}"),
              openBrace < closeBrace else {
            return nil
        }
        return String(text[openBrace...closeBrace])
    }
}
