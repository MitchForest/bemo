import Core
import Foundation
import Models
import SwiftData

/// Sendable snapshot of a card with all data needed for a review session.
/// Created by PersistenceActor, consumed by the review session builder in AppFeature.
public struct CardSnapshot: Sendable, Equatable, Identifiable {
    public var id: PersistentIdentifier
    public var entryID: PersistentIdentifier
    public var fieldValues: [String: FieldValue]
    public var templateName: String
    public var promptSlots: [Slot]
    public var responseMode: ResponseMode
    public var evaluatorConfig: EvaluatorConfig
    public var targetFields: [FieldRef]
    public var xpValue: Double
    public var cardState: CardState
    public var scaffoldingState: ScaffoldingState
    public var scaffoldingEnabled: Bool

    public init(
        id: PersistentIdentifier,
        entryID: PersistentIdentifier,
        fieldValues: [String: FieldValue],
        templateName: String,
        promptSlots: [Slot],
        responseMode: ResponseMode,
        evaluatorConfig: EvaluatorConfig,
        targetFields: [FieldRef],
        xpValue: Double,
        cardState: CardState,
        scaffoldingState: ScaffoldingState = ScaffoldingState(),
        scaffoldingEnabled: Bool = true
    ) {
        self.id = id
        self.entryID = entryID
        self.fieldValues = fieldValues
        self.templateName = templateName
        self.promptSlots = promptSlots
        self.responseMode = responseMode
        self.evaluatorConfig = evaluatorConfig
        self.targetFields = targetFields
        self.xpValue = xpValue
        self.cardState = cardState
        self.scaffoldingState = scaffoldingState
        self.scaffoldingEnabled = scaffoldingEnabled
    }
}

extension PersistenceActor {
    /// Fetch cards for a review session as Sendable snapshots.
    /// Returns due cards + new cards up to the limit, with all data needed for the review UI.
    public func fetchCardSnapshots(
        deckID: PersistentIdentifier,
        now: Date,
        limit: Int? = nil
    ) throws -> [CardSnapshot] {
        guard let deck = fetchDeck(deckID) else { return [] }

        let allCards = deck.entries.flatMap(\.cards)
        let newPhase = CardPhase.new.rawValue
        let effectiveLimit = max(limit ?? deck.sessionCardLimit, 0)

        guard effectiveLimit > 0 else { return [] }

        // Due cards (nextDue <= now, excluding brand-new unreviewed cards)
        let dueCards = allCards
            .filter { $0.nextDue <= now && $0.fsrsPhaseRaw != newPhase }
            .sorted { $0.nextDue < $1.nextDue }

        // New cards (never reviewed)
        let newCards = allCards
            .filter { $0.fsrsPhaseRaw == newPhase }
            .sorted { $0.createdAt < $1.createdAt }

        // Mix: ~80% review, ~20% new (fill from either pool if not enough)
        let reviewLimit = min(dueCards.count, Int(Double(effectiveLimit) * 0.8))
        let newLimit = min(newCards.count, effectiveLimit - reviewLimit)
        let extraReview = min(dueCards.count - reviewLimit, effectiveLimit - reviewLimit - newLimit)

        let selected = Array(dueCards.prefix(reviewLimit + extraReview))
            + Array(newCards.prefix(newLimit))

        return try selected.prefix(effectiveLimit).compactMap { card in
            try buildSnapshot(card: card)
        }
    }

    /// Build a single CardSnapshot from a CardModel.
    private func buildSnapshot(card: CardModel) throws -> CardSnapshot? {
        guard let entry = card.entry,
              let template = card.template else { return nil }

        let fieldValues = try entry.decodedFieldValues()
        let promptSlots = try template.decodedPromptSlots()
        let responseMode = try template.decodedResponseMode()
        let evaluatorConfig = try template.decodedEvaluatorConfig()
        let targetFields = try template.decodedTargetFields()
        let cardState = try card.decodedCardState()
        let difficultyLevel = try card.decodedDifficultyLevel()

        let scaffoldingState = ScaffoldingState(
            difficultyLevel: difficultyLevel,
            consecutiveSuccesses: card.consecutiveSuccesses,
            consecutiveFailures: card.consecutiveFailures
        )

        let deck = entry.deck
        let scaffoldingEnabled = deck?.scaffoldingEnabled ?? true

        return CardSnapshot(
            id: card.persistentModelID,
            entryID: entry.persistentModelID,
            fieldValues: fieldValues,
            templateName: template.name,
            promptSlots: promptSlots,
            responseMode: responseMode,
            evaluatorConfig: evaluatorConfig,
            targetFields: targetFields,
            xpValue: template.xpValue,
            cardState: cardState,
            scaffoldingState: scaffoldingState,
            scaffoldingEnabled: scaffoldingEnabled
        )
    }

    /// Fetch all field values for a given target field across all entries in a deck.
    /// Used to generate distractors for Select-mode cards.
    public func fetchDistractorPool(
        deckID: PersistentIdentifier,
        fieldName: String,
        excludeEntryID: PersistentIdentifier
    ) throws -> [String] {
        guard let deck = fetchDeck(deckID) else { return [] }
        var results: [String] = []
        for entry in deck.entries where entry.persistentModelID != excludeEntryID {
            if let value = try entry.displayValue(for: fieldName), !value.isEmpty {
                results.append(value)
            }
        }
        return results
    }
}
