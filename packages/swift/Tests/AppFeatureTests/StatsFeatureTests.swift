import AppFeature
import ComposableArchitecture
import Core
import Foundation
import Models
import Persistence
import SwiftData
import Testing

@Suite("StatsFeature")
@MainActor
struct StatsFeatureTests {
    private func makeSeededPersistence() async throws -> PersistenceClient {
        let persistence = try PersistenceClient.inMemory()
        try await persistence.actor.seedIfNeeded()
        return persistence
    }

    @Test("onAppear loads deck stats")
    func onAppearLoadsStats() async throws {
        let persistence = try await makeSeededPersistence()
        let deck = try #require(try await persistence.actor.fetchDeckSummaries().first)

        // Pre-fetch expected stats
        let expectedStats = try await persistence.actor.fetchDeckStats(deckID: deck.id)

        let store = TestStore(
            initialState: StatsFeature.State(
                deckID: deck.id,
                deckName: deck.name
            )
        ) {
            StatsFeature()
        } withDependencies: {
            $0.persistence = persistence
        }

        await store.send(.onAppear)
        await store.receive(\.statsLoaded) {
            $0.isLoading = false
            $0.loadError = nil
            $0.stats = expectedStats
        }
    }

    @Test("Stats show zero retention when no reviews exist")
    func noReviewsShowZeroRetention() async throws {
        let persistence = try await makeSeededPersistence()
        let deck = try #require(try await persistence.actor.fetchDeckSummaries().first)

        let stats = try await persistence.actor.fetchDeckStats(deckID: deck.id)
        #expect(stats.retentionRate == 0)
        #expect(stats.templateAccuracy.isEmpty)
        #expect(stats.dueToday >= 0)
    }

    @Test("Stats reflect review data after completing reviews")
    func statsReflectReviews() async throws {
        let persistence = try await makeSeededPersistence()
        let deck = try #require(try await persistence.actor.fetchDeckSummaries().first)
        let cards = try await persistence.actor.fetchCardSnapshots(deckID: deck.id, now: .now)

        // Record some reviews
        for (index, card) in cards.prefix(3).enumerated() {
            let correct = index < 2 // 2 correct, 1 incorrect
            let review = try ReviewModel(
                userResponse: .recall(correct: correct),
                grade: Grade(correct: correct, score: correct ? 1.0 : 0.0, feedback: "", confidence: 1.0),
                rating: correct ? .good : .again,
                xpEarned: correct ? 0.5 : 0.0
            )
            try await persistence.actor.recordReview(
                cardID: card.id,
                review: review,
                newState: card.cardState
            )
        }

        let stats = try await persistence.actor.fetchDeckStats(deckID: deck.id)
        // 2 out of 3 correct
        let expectedRetention = 2.0 / 3.0
        #expect(abs(stats.retentionRate - expectedRetention) < 0.01)
        #expect(!stats.templateAccuracy.isEmpty)
    }

    @Test("Empty stats snapshot for deck with no reviews")
    func emptyDeckStats() async throws {
        let persistence = try await makeSeededPersistence()
        let deck = try #require(try await persistence.actor.fetchDeckSummaries().first)

        let stats = try await persistence.actor.fetchDeckStats(deckID: deck.id)

        // No reviews have been recorded, so retention should be zero
        #expect(stats.retentionRate == 0)
        #expect(stats.templateAccuracy.isEmpty)
        // Due counts should reflect seeded cards
        #expect(stats.dueToday >= 0)
        #expect(stats.dueThisWeek >= stats.dueToday)
    }
}
