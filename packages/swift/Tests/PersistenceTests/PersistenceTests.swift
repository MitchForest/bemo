import Core
import Foundation
import Models
import Persistence
import SwiftData
import Testing

@Suite("Persistence")
struct PersistenceTests {
    @Test func fetchDeckDetailLoadsAcrossFreshActorContext() async throws {
        let container = try ModelContainerSetup.makeInMemoryContainer()
        let seedingClient = PersistenceClient.live(container: container)
        try await seedingClient.actor.seedIfNeeded()

        let summaries = try await seedingClient.actor.fetchDeckSummaries()
        let firstDeck = try #require(summaries.first)

        let freshClient = PersistenceClient.live(container: container)
        let detail = try await freshClient.actor.fetchDeckDetail(id: firstDeck.id)

        #expect(detail != nil)
        #expect(detail?.entryCount == firstDeck.entryCount)
        #expect(detail?.cardCount == firstDeck.cardCount)
    }

    @Test func entrySummariesUseSchemaFieldOrderForPreview() async throws {
        let client = try PersistenceClient.inMemory()
        try await client.actor.seedIfNeeded()

        let deck = try #require(try await client.actor.fetchDeckSummaries().first { $0.name == "Starter Vocabulary" })
        let entries = try await client.actor.fetchEntrySummaries(deckID: deck.id)
        let entry = try #require(entries.first { $0.title == "enormous" })

        #expect(entry.title == "enormous")
        #expect(entry.subtitle == "Extremely large in size or amount")
    }

    @Test func reviewModelStoresTypedUserResponseExplicitly() throws {
        let review = try ReviewModel(
            userResponse: .handwriting(imageFilePath: "/tmp/answer.png"),
            grade: Grade(correct: true, score: 1.0),
            rating: .good,
            xpEarned: 0.5
        )

        #expect(try review.decodedUserResponse() == .handwriting(imageFilePath: "/tmp/answer.png"))
        #expect(try review.decodedResponseMode() == .handwrite)
        #expect(try review.decodedRating() == .good)
    }

    @Test func entryModelThrowsOnInvalidFieldValuePayload() {
        let entry = EntryModel(fieldValuesData: Data("not-json".utf8))

        #expect(throws: ModelDataError.self) {
            try entry.decodedFieldValues()
        }
    }

    @Test func cardTemplateModelThrowsOnInvalidResponseModeRawValue() {
        let template = CardTemplateModel(
            definitionID: "bad-template",
            name: "Broken",
            responseModeRaw: "bogus",
            xpValue: 1.0
        )

        #expect(throws: ModelDataError.self) {
            try template.decodedResponseMode()
        }
    }

    @Test func cardModelThrowsOnInvalidFSRSPhaseRawValue() {
        let card = CardModel(fsrsPhaseRaw: "not-a-phase")

        #expect(throws: ModelDataError.self) {
            try card.decodedCardState()
        }
    }

    @Test func accumulateSessionResultTracksZeroXPSessions() async throws {
        let client = try PersistenceClient.inMemory()

        _ = try await client.actor.accumulateSessionResult(
            dateString: "2026-04-13",
            xpEarned: 0,
            cardsReviewed: 4
        )

        let record = try #require(
            try await client.actor.fetchDayRecordSnapshots(from: "2026-04-13", to: "2026-04-13").first
        )
        #expect(record.xpEarned == 0)
        #expect(record.cardsReviewed == 4)
        #expect(record.sessionCount == 1)
        let stored = try await client.actor.fetchDailyProgress(todayDateString: "2026-04-13")
        #expect(stored.todayXP == 0)
        #expect(stored.goalMet == false)
    }

    @Test func toggleDayTypeBlocksMonthlyFreezeLimit() async throws {
        let client = try PersistenceClient.inMemory()
        let freezeDates = [
            "2026-05-15", "2026-05-16", "2026-05-17", "2026-05-18", "2026-05-19",
            "2026-05-20", "2026-05-21", "2026-05-22", "2026-05-23", "2026-05-24"
        ]

        for dateString in freezeDates {
            try await client.actor.upsertDayRecordVoid(dateString: dateString, dayType: .freeze)
        }

        let result = try await client.actor.toggleDayType(dateString: "2026-05-30", dayType: .freeze)
        #expect(result == .monthlyLimitReached(used: 10))
        let blocked = try await client.actor.fetchDayRecordSnapshots(from: "2026-05-30", to: "2026-05-30")
        #expect(blocked.isEmpty)
    }

    @Test func preferencesRoundTripThroughPersistence() async throws {
        let client = try PersistenceClient.inMemory()
        let preferences = UserPreferences(
            dailyXPGoal: 30,
            sessionCardLimit: 25,
            startingDifficultyLevel: 2,
            autoplayAudio: false,
            preferHandwriting: false,
            hapticsEnabled: false,
            soundEffectsEnabled: true
        )

        try await client.actor.updatePreferences(preferences)

        let stored = try await client.actor.fetchPreferences()
        #expect(stored == preferences)

        let profile = try await client.actor.fetchProfileSnapshot()
        #expect(profile.dailyXPGoal == 30)
    }

    @Test @MainActor func corruptedPreferencesThrowExplicitError() async throws {
        let container = try ModelContainerSetup.makeInMemoryContainer()
        let client = PersistenceClient(actor: PersistenceActor(modelContainer: container))
        try await client.actor.seedIfNeeded()

        let profileFetch = FetchDescriptor<UserProfileModel>()
        let profile = try #require(try container.mainContext.fetch(profileFetch).first)
        profile.preferencesJSON = "{bad json"
        try container.mainContext.save()

        do {
            _ = try await client.actor.fetchPreferences()
            Issue.record("Expected corrupted preferences to throw")
        } catch let error as PersistenceError {
            #expect(
                error == .invalidPreferencesData(
                    "Saved settings are corrupted. Open Settings to restore defaults."
                )
            )
        }
    }

    @Test func deckStatsReturnsRequestedHistoryWindow() async throws {
        let client = try PersistenceClient.inMemory()
        try await client.actor.seedIfNeeded()

        let deck = try #require(try await client.actor.fetchDeckSummaries().first)
        let card = try #require(
            try await client.actor.fetchCardSnapshots(deckID: deck.id, now: .now, limit: 1).first
        )

        let now = Date()
        for offset in 0..<20 {
            let review = ReviewModel(
                timestamp: now.addingTimeInterval(-Double(offset) * 24 * 3600),
                userResponseData: try JSONEncoder().encode(UserResponse.recall(correct: true)),
                gradeCorrect: true,
                gradeScore: 1.0,
                xpEarned: 0.25,
                ratingRaw: Rating.good.rawValue
            )
            try await client.actor.recordReview(
                cardID: card.id,
                review: review,
                newState: card.cardState
            )
        }

        let stats = try await client.actor.fetchDeckStats(deckID: deck.id, days: 20)
        #expect(stats.reviewHistory.count == 20)
        #expect(stats.reviewHistory.reduce(0) { $0 + $1.count } == 20)
    }
}
