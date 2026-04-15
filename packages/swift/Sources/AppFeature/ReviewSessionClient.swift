import ComposableArchitecture
import Core
import Foundation
import Persistence
import SwiftData

enum ReviewSessionError: Error, Sendable, Equatable, LocalizedError {
    case noSupportedCards

    var errorDescription: String? {
        switch self {
        case .noSupportedCards:
            "This deck only contains response modes that are not implemented in this build yet."
        }
    }
}

/// Builds a review session: fetches cards, renders prompts, generates distractors, interleaves.
public struct ReviewSessionClient: Sendable {
    public var buildSession: @Sendable (
        _ deckID: PersistentIdentifier,
        _ now: Date,
        _ preferences: UserPreferences
    ) async throws -> [ReviewCard]

    public init(
        buildSession: @escaping @Sendable (PersistentIdentifier, Date, UserPreferences) async throws -> [ReviewCard]
    ) {
        self.buildSession = buildSession
    }
}

extension ReviewSessionClient {
    /// Build a live session from the persistence layer.
    public static func live(persistence: PersistenceClient) -> ReviewSessionClient {
        ReviewSessionClient { deckID, now, prefs in
            let actor = persistence.actor

            // 1. Fetch card snapshots (persistence handles mix ratio)
            let snapshots = try await actor.fetchCardSnapshots(
                deckID: deckID,
                now: now,
                limit: prefs.sessionCardLimit
            )

            // 2. Filter to the response modes implemented in the current build.
            let supported = snapshots.filter {
                $0.responseMode == .recall
                    || $0.responseMode == .select
                    || $0.responseMode == .type
                    || $0.responseMode == .handwrite
                    || $0.responseMode == .speak
                    || $0.responseMode == .compose
            }
            if !snapshots.isEmpty && supported.isEmpty {
                throw ReviewSessionError.noSupportedCards
            }
            let candidates = supported

            // 3. Build ReviewCards with rendered prompts, distractors, and scaffolding overrides
            var reviewCards: [ReviewCard] = []
            for snapshot in candidates {
                let prompt = renderPrompt(snapshot: snapshot)
                let expectedAnswer = extractExpectedAnswer(snapshot: snapshot)

                // Determine effective response mode and evaluator config
                var effectiveMode = snapshot.responseMode
                var effectiveConfig = snapshot.evaluatorConfig
                let maxDifficultyLevel = ResponseModeMapper.maxSupportedDifficultyLevel(
                    templateResponseMode: snapshot.responseMode,
                    evaluatorChain: snapshot.evaluatorConfig.evaluatorChain
                )
                var hint: String?

                if snapshot.scaffoldingEnabled {
                    let level = min(snapshot.scaffoldingState.difficultyLevel, maxDifficultyLevel)
                    effectiveMode = ResponseModeMapper.effectiveResponseMode(
                        difficultyLevel: level,
                        templateResponseMode: snapshot.responseMode,
                        evaluatorChain: snapshot.evaluatorConfig.evaluatorChain
                    )
                    effectiveConfig = ResponseModeMapper.remappedEvaluatorConfig(
                        effectiveMode: effectiveMode,
                        templateConfig: snapshot.evaluatorConfig
                    )

                    // Generate hint for cued-recall (level 2) cards
                    if level == .cuedRecall && effectiveMode == .type {
                        hint = ResponseModeMapper.firstLetterHint(for: expectedAnswer)
                    }
                }

                // Apply handwriting preference override
                if !prefs.preferHandwriting && effectiveMode == .handwrite {
                    effectiveMode = .type
                    effectiveConfig = ResponseModeMapper.remappedEvaluatorConfig(
                        effectiveMode: .type,
                        templateConfig: snapshot.evaluatorConfig
                    )
                }

                // Generate distractors for select-mode cards
                var distractors: [String] = []
                if effectiveMode == .recall || effectiveMode == .select {
                    let targetField = snapshot.targetFields.first?.fieldName ?? ""
                    if !targetField.isEmpty {
                        let pool = try await actor.fetchDistractorPool(
                            deckID: deckID,
                            fieldName: targetField,
                            excludeEntryID: snapshot.entryID
                        )
                        distractors = Array(pool.shuffled().prefix(3))
                    }
                }

                reviewCards.append(ReviewCard(
                    id: snapshot.id,
                    prompt: prompt,
                    responseMode: effectiveMode,
                    expectedAnswer: expectedAnswer,
                    xpValue: snapshot.xpValue,
                    templateName: snapshot.templateName,
                    distractors: distractors,
                    cardState: snapshot.cardState,
                    evaluatorConfig: effectiveConfig,
                    scaffoldingState: snapshot.scaffoldingState,
                    scaffoldingEnabled: snapshot.scaffoldingEnabled,
                    maxDifficultyLevel: maxDifficultyLevel,
                    hint: hint
                ))
            }

            // 4. Interleave: no same-entry back-to-back
            return interleave(reviewCards, snapshots: candidates)
        }
    }
}

// MARK: - Helpers

private func renderPrompt(snapshot: CardSnapshot) -> [PromptItem] {
    snapshot.promptSlots.compactMap { slot in
        guard let fieldValue = snapshot.fieldValues[slot.fieldName] else { return nil }
        return PromptItem(
            label: slot.fieldName,
            value: fieldValue.displayText,
            modality: slot.modality
        )
    }
}

private func extractExpectedAnswer(snapshot: CardSnapshot) -> String {
    guard let targetField = snapshot.targetFields.first else { return "" }
    return snapshot.fieldValues[targetField.fieldName]?.displayText ?? ""
}

/// Reorder cards so no two adjacent cards share the same entry.
/// Simple approach: shuffle, then fix violations with a single pass.
private func interleave(_ cards: [ReviewCard], snapshots: [CardSnapshot]) -> [ReviewCard] {
    guard cards.count > 1 else { return cards }

    // Map card ID → entry ID for adjacency checking
    let entryIDMap = Dictionary(
        uniqueKeysWithValues: snapshots.map { ($0.id, $0.entryID) }
    )

    var result = cards.shuffled()

    // Single pass: if card[i] and card[i+1] share an entry, swap card[i+1] with the next different-entry card
    for i in 0..<(result.count - 1) {
        let currentEntryID = entryIDMap[result[i].id]
        let nextEntryID = entryIDMap[result[i + 1].id]

        if currentEntryID == nextEntryID {
            // Find the next card with a different entry to swap with
            for j in (i + 2)..<result.count where entryIDMap[result[j].id] != currentEntryID {
                result.swapAt(i + 1, j)
                break
            }
        }
    }

    return result
}

// MARK: - TCA Dependency

private enum ReviewSessionClientKey: DependencyKey {
    static var liveValue: ReviewSessionClient {
        @Dependency(\.persistence) var persistence
        return .live(persistence: persistence)
    }

    static var testValue: ReviewSessionClient {
        ReviewSessionClient { _, _, _ in [] }
    }
}

extension DependencyValues {
    public var reviewSession: ReviewSessionClient {
        get { self[ReviewSessionClientKey.self] }
        set { self[ReviewSessionClientKey.self] = newValue }
    }
}
