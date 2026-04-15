import Core

/// Pure functions for mapping a card's difficulty level to an effective response mode
/// and remapping the evaluator config to match. Used by `ReviewSessionClient` when
/// scaffolding is enabled.
public enum ResponseModeMapper {

    /// Determine the effective response mode for a card given its difficulty level
    /// and the template's evaluator chain. If the template can't support the
    /// scaffolded level's preferred mode, clamp to the highest supported level.
    public static func effectiveResponseMode(
        difficultyLevel: DifficultyLevel,
        templateResponseMode: ResponseMode,
        evaluatorChain: [EvaluatorType]
    ) -> ResponseMode {
        let maxDifficultyLevel = maxSupportedDifficultyLevel(
            templateResponseMode: templateResponseMode,
            evaluatorChain: evaluatorChain
        )
        let effectiveLevel = min(difficultyLevel, maxDifficultyLevel)
        return effectiveLevel.preferredResponseMode
    }

    /// Compute the highest adaptive level a template can truthfully support.
    /// The authored response mode defines the ceiling; scaffolding can only make
    /// cards easier than that, not more generative than the template was built for.
    public static func maxSupportedDifficultyLevel(
        templateResponseMode: ResponseMode,
        evaluatorChain: [EvaluatorType]
    ) -> DifficultyLevel {
        switch templateResponseMode {
        case .recall, .select:
            return .recognition

        case .type, .handwrite, .handwriteWithWork, .speak:
            return .freeRecall

        case .compose:
            let llmTypes: Set<EvaluatorType> = [.llmUsage, .llmSemantic, .llmRubric]
            let hasLLM = evaluatorChain.contains { llmTypes.contains($0) }
            return hasLLM ? .productiveUse : .freeRecall
        }
    }

    /// Remap the evaluator config for the effective response mode.
    /// When scaffolding overrides the template's response mode, the evaluator chain
    /// must be adapted to match the new input type.
    public static func remappedEvaluatorConfig(
        effectiveMode: ResponseMode,
        templateConfig: EvaluatorConfig
    ) -> EvaluatorConfig {
        switch effectiveMode {
        case .select, .recall:
            // Select and recall always use exact match
            return EvaluatorConfig(evaluatorChain: [.exactMatch])

        case .type:
            // Strip OCR and speech evaluators — user is typing
            let filtered = templateConfig.evaluatorChain.filter {
                $0 != .ocrMatch && $0 != .speechMatch
            }
            if filtered.isEmpty {
                return EvaluatorConfig(
                    evaluatorChain: [.fuzzyMatch],
                    fuzzyThreshold: templateConfig.fuzzyThreshold
                )
            }
            return EvaluatorConfig(
                evaluatorChain: filtered,
                fuzzyThreshold: templateConfig.fuzzyThreshold
            )

        case .handwrite:
            // Needs OCR in the chain; add if missing
            if templateConfig.evaluatorChain.contains(.ocrMatch) {
                return templateConfig
            }
            return EvaluatorConfig(
                evaluatorChain: [.ocrMatch, .fuzzyMatch],
                fuzzyThreshold: templateConfig.fuzzyThreshold
            )

        case .compose:
            // Needs LLM evaluators; if the template has one, use it
            let llmTypes: Set<EvaluatorType> = [.llmUsage, .llmSemantic, .llmRubric]
            let hasLLM = templateConfig.evaluatorChain.contains { llmTypes.contains($0) }
            if hasLLM {
                return templateConfig
            }
            return EvaluatorConfig(evaluatorChain: [.llmUsage])

        case .speak:
            // Needs speech match
            if templateConfig.evaluatorChain.contains(.speechMatch) {
                return templateConfig
            }
            return EvaluatorConfig(
                evaluatorChain: [.speechMatch, .fuzzyMatch],
                fuzzyThreshold: templateConfig.fuzzyThreshold ?? 0.7
            )

        case .handwriteWithWork:
            return templateConfig
        }
    }

    /// Generate a first-letter hint from an expected answer.
    /// Returns "d________" for "definition" (first char + underscores for remaining length).
    public static func firstLetterHint(for expectedAnswer: String) -> String? {
        let trimmed = expectedAnswer.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let first = trimmed.first else { return nil }
        let remaining = trimmed.count - 1
        guard remaining > 0 else { return String(first) }
        return String(first) + String(repeating: "_", count: remaining)
    }

}
