import AppFeature
import Core
import Foundation
import Persistence
import SwiftData
import Testing

@Suite("ReviewSession Service")
@MainActor
struct ReviewSessionTests {

    private func makeSeededPersistence() async throws -> PersistenceClient {
        let persistence = try PersistenceClient.inMemory()
        try await persistence.actor.seedIfNeeded()
        return persistence
    }

    // MARK: - Card snapshot fetching

    @Test("fetchCardSnapshots returns cards with all required fields")
    func cardSnapshotsHaveAllFields() async throws {
        let persistence = try await makeSeededPersistence()
        let decks = try await persistence.actor.fetchDeckSummaries()
        let vocabDeck = try #require(decks.first { $0.name == "Starter Vocabulary" })

        let snapshots = try await persistence.actor.fetchCardSnapshots(
            deckID: vocabDeck.id, now: .now, limit: 5
        )

        #expect(!snapshots.isEmpty)
        for snapshot in snapshots {
            #expect(!snapshot.templateName.isEmpty)
            #expect(!snapshot.promptSlots.isEmpty)
            #expect(!snapshot.targetFields.isEmpty)
            #expect(snapshot.xpValue > 0)
        }
    }

    @Test("fetchCardSnapshots respects limit")
    func cardSnapshotsRespectsLimit() async throws {
        let persistence = try await makeSeededPersistence()
        let decks = try await persistence.actor.fetchDeckSummaries()
        let vocabDeck = try #require(decks.first { $0.name == "Starter Vocabulary" })

        let snapshots = try await persistence.actor.fetchCardSnapshots(
            deckID: vocabDeck.id, now: .now, limit: 3
        )
        #expect(snapshots.count <= 3)
    }

    @Test("fetchCardSnapshots includes new cards when no due cards exist")
    func newCardsIncludedWhenNoDue() async throws {
        let persistence = try await makeSeededPersistence()
        let decks = try await persistence.actor.fetchDeckSummaries()
        let vocabDeck = try #require(decks.first { $0.name == "Starter Vocabulary" })

        // All cards are new (never reviewed), so they should be included
        let snapshots = try await persistence.actor.fetchCardSnapshots(
            deckID: vocabDeck.id, now: .now, limit: 20
        )
        #expect(!snapshots.isEmpty, "Should include new cards even when no due cards")
    }

    // MARK: - Mix ratio

    @Test("Mix ratio prefers review cards over new cards when both available")
    func mixRatioPrefersReviewCards() async throws {
        let persistence = try await makeSeededPersistence()
        let decks = try await persistence.actor.fetchDeckSummaries()
        let vocabDeck = try #require(decks.first { $0.name == "Starter Vocabulary" })

        // First, get all cards and mark some as reviewed (phase != new)
        let allSnapshots = try await persistence.actor.fetchCardSnapshots(
            deckID: vocabDeck.id, now: .now, limit: 40
        )

        // Mark first 5 cards as having been reviewed (set phase to review with a past due date)
        for snapshot in allSnapshots.prefix(5) {
            var state = snapshot.cardState
            state.phase = .review
            state.stability = 2.0
            state.difficulty = 5.0
            state.lastReview = Date.now.addingTimeInterval(-86400)
            state.nextDue = Date.now.addingTimeInterval(-3600) // due 1 hour ago
            try await persistence.actor.updateCardState(snapshot.id, newState: state)
        }

        let snapshots = try await persistence.actor.fetchCardSnapshots(
            deckID: vocabDeck.id, now: .now, limit: 10
        )

        // Should have some review cards (due) and some new cards
        let reviewCards = snapshots.filter { $0.cardState.phase == .review }
        let newCards = snapshots.filter { $0.cardState.phase == .new }

        // With 5 due and many new, limit 10: expect ~80% review = ~4-5 review + ~2-5 new
        #expect(reviewCards.count >= 4, "Should prefer review cards: got \(reviewCards.count)")
        #expect(!newCards.isEmpty, "Should include some new cards: got \(newCards.count)")
    }

    // MARK: - Distractor pool

    @Test("fetchDistractorPool returns values excluding the given entry")
    func distractorPoolExcludesEntry() async throws {
        let persistence = try await makeSeededPersistence()
        let decks = try await persistence.actor.fetchDeckSummaries()
        let vocabDeck = try #require(decks.first { $0.name == "Starter Vocabulary" })

        let entries = try await persistence.actor.fetchEntrySummaries(deckID: vocabDeck.id)
        let firstEntry = try #require(entries.first)

            let pool = try await persistence.actor.fetchDistractorPool(
            deckID: vocabDeck.id,
            fieldName: "word",
            excludeEntryID: firstEntry.id
        )

        // Should have 9 words (10 vocab entries - 1 excluded)
        #expect(pool.count == 9, "Expected 9 distractors, got \(pool.count)")
        // First entry's word should not be in pool
        #expect(!pool.contains(firstEntry.title),
                "Distractor pool should not contain the excluded entry's word")
    }

    // MARK: - Interleaving

    @Test("Session builder interleaves cards so no same-entry is back-to-back")
    func sessionInterleaving() async throws {
        let persistence = try await makeSeededPersistence()
        let decks = try await persistence.actor.fetchDeckSummaries()
        let vocabDeck = try #require(decks.first { $0.name == "Starter Vocabulary" })

        // Build a session — each vocab entry has 4 templates, so there will be
        // multiple cards per entry that need interleaving
        let session = ReviewSessionClient.live(persistence: persistence)
        let preferences = try await persistence.actor.fetchPreferences()
        let cards = try await session.buildSession(vocabDeck.id, .now, preferences)

        guard cards.count > 1 else { return }

        // Get the entry IDs for adjacency check via card snapshots
        let snapshots = try await persistence.actor.fetchCardSnapshots(
            deckID: vocabDeck.id, now: .now, limit: 40
        )
        let entryIDByCard = Dictionary(
            uniqueKeysWithValues: snapshots.map { ($0.id, $0.entryID) }
        )

        // Check no adjacent cards share the same entry
        var adjacentSameEntryCount = 0
        for idx in 0..<(cards.count - 1) {
            let entryA = entryIDByCard[cards[idx].id]
            let entryB = entryIDByCard[cards[idx + 1].id]
            if entryA == entryB {
                adjacentSameEntryCount += 1
            }
        }

        // Allow at most a small number of violations (perfect interleaving may not
        // always be possible if many cards share few entries)
        let maxAllowedViolations = cards.count / 10
        #expect(adjacentSameEntryCount <= maxAllowedViolations,
                "Too many adjacent same-entry pairs: \(adjacentSameEntryCount) (max \(maxAllowedViolations))")
    }

    @Test("Session cards have supported response modes")
    func sessionCardsHaveSupportedModes() async throws {
        let persistence = try await makeSeededPersistence()
        let decks = try await persistence.actor.fetchDeckSummaries()
        let vocabDeck = try #require(decks.first { $0.name == "Starter Vocabulary" })

        let session = ReviewSessionClient.live(persistence: persistence)
        let preferences = try await persistence.actor.fetchPreferences()
        let cards = try await session.buildSession(vocabDeck.id, .now, preferences)

        for card in cards {
            let supported = card.responseMode == .recall
                || card.responseMode == .select
                || card.responseMode == .type
                || card.responseMode == .handwrite
                || card.responseMode == .speak
                || card.responseMode == .compose
            #expect(supported, "Unexpected response mode: \(card.responseMode)")
        }

        // With scaffolding enabled (default), new cards start at level 1 (recognition → select)
        #expect(cards.contains { $0.responseMode == .select },
                "Expected select cards — new cards start at level 1 with scaffolding")
    }

    @Test("Session builder accepts handwrite-only decks (math) — scaffolded to select at level 1")
    func sessionAcceptsHandwriteDecks() async throws {
        let persistence = try await makeSeededPersistence()
        let decks = try await persistence.actor.fetchDeckSummaries()
        let mathDeck = try #require(decks.first { $0.name == "Times Tables" })

        let session = ReviewSessionClient.live(persistence: persistence)
        let preferences = try await persistence.actor.fetchPreferences()
        let cards = try await session.buildSession(mathDeck.id, .now, preferences)

        #expect(!cards.isEmpty, "Math deck should produce cards")
        // With scaffolding enabled, all new cards (level 1) are mapped to select mode
        for card in cards {
            #expect(card.responseMode == .select,
                    "New math cards at level 1 should be scaffolded to select mode, got \(card.responseMode)")
        }
    }
}
