import AppFeature
import ComposableArchitecture
import Core
import Foundation
import Models
import Persistence
import SwiftData
import Testing

private actor FeedbackRecorder {
    private var events: [String] = []

    func record(_ event: String) {
        events.append(event)
    }

    func snapshot() -> [String] {
        events
    }
}

@Suite("AppFeature")
@MainActor
struct AppFeatureTests {
    private func makeSeededPersistence() async throws -> PersistenceClient {
        let persistence = try PersistenceClient.inMemory()
        try await persistence.actor.seedIfNeeded()
        return persistence
    }

    private func makeCompletedReviewState(
        deckID: PersistentIdentifier,
        deckName: String,
        cardID: PersistentIdentifier,
        totalXP: Double,
        totalAnswered: Int
    ) -> ReviewFeature.State {
        var review = ReviewFeature.State(deckID: deckID, deckName: deckName)
        review.cards = [
            ReviewCard(
                id: cardID,
                prompt: [PromptItem(label: "prompt", value: "test", modality: .text)],
                responseMode: .recall,
                expectedAnswer: "test",
                xpValue: 1.0,
                templateName: "Test",
                cardState: CardState(),
                evaluatorConfig: EvaluatorConfig(evaluatorChain: [.selfGraded])
            )
        ]
        review.currentIndex = review.cards.count
        review.isLoading = false
        review.totalXP = totalXP
        review.totalAnswered = totalAnswered
        return review
    }

    @Test func deckListFeatureLoadsDecks() async throws {
        let persistence = try await makeSeededPersistence()
        let expectedDecks = try await persistence.actor.fetchDeckSummaries()

        let store = TestStore(initialState: DeckListFeature.State(isLoading: false)) {
            DeckListFeature()
        } withDependencies: {
            $0.persistence = persistence
        }

        await store.send(.onAppear) {
            $0.isLoading = true
        }
        await store.receive(\.decksLoaded) {
            $0.decks = expectedDecks
            $0.isLoading = false
        }
    }

    @Test func deckDetailFeatureLoadsDeckSummary() async throws {
        let persistence = try await makeSeededPersistence()
        let deck = try #require(try await persistence.actor.fetchDeckSummaries().first)
        let expectedDetail = try #require(try await persistence.actor.fetchDeckDetail(id: deck.id))

        var initialState = DeckDetailFeature.State(
            deckID: deck.id,
            name: deck.name,
            description: deck.description
        )
        initialState.isLoading = false

        let store = TestStore(initialState: initialState) {
            DeckDetailFeature()
        } withDependencies: {
            $0.persistence = persistence
        }

        await store.send(.onAppear) {
            $0.isLoading = true
        }
        await store.receive(\.loaded) {
            $0.name = expectedDetail.name
            $0.description = expectedDetail.description
            $0.entryCount = expectedDetail.entryCount
            $0.cardCount = expectedDetail.cardCount
            $0.dueCount = expectedDetail.dueCount
            $0.entries = expectedDetail.entries
            $0.isLoading = false
        }
    }

    @Test func deckDetailFeatureReloadsUpdatedMetadata() async throws {
        let persistence = try await makeSeededPersistence()
        let deck = try #require(try await persistence.actor.fetchDeckSummaries().first)
        try await persistence.actor.updateDeck(
            deck.id,
            name: "Renamed Deck",
            description: "Updated description"
        )
        let expectedDetail = try #require(try await persistence.actor.fetchDeckDetail(id: deck.id))

        let store = TestStore(
            initialState: DeckDetailFeature.State(
                deckID: deck.id,
                name: deck.name,
                description: deck.description
            )
        ) {
            DeckDetailFeature()
        } withDependencies: {
            $0.persistence = persistence
        }

        await store.send(.onAppear)
        await store.receive(\.loaded) {
            $0.name = expectedDetail.name
            $0.description = expectedDetail.description
            $0.entryCount = expectedDetail.entryCount
            $0.cardCount = expectedDetail.cardCount
            $0.dueCount = expectedDetail.dueCount
            $0.entries = expectedDetail.entries
            $0.isLoading = false
        }
    }

    @Test func entryListFeatureLoadsEntries() async throws {
        let persistence = try await makeSeededPersistence()
        let deck = try #require(try await persistence.actor.fetchDeckSummaries().first)
        let expectedEntries = try await persistence.actor.fetchEntrySummaries(deckID: deck.id)

        var initialState = EntryListFeature.State(
            deckID: deck.id,
            deckName: deck.name
        )
        initialState.isLoading = false

        let store = TestStore(initialState: initialState) {
            EntryListFeature()
        } withDependencies: {
            $0.persistence = persistence
        }

        await store.send(.onAppear) {
            $0.isLoading = true
        }
        await store.receive(\.loaded) {
            $0.entries = expectedEntries
            $0.isLoading = false
        }
    }

    @Test func appFeatureNavigatesDeckToEntries() async throws {
        let persistence = try await makeSeededPersistence()
        let deck = try #require(try await persistence.actor.fetchDeckSummaries().first)

        let store = TestStore(
            initialState: AppFeature.State(
                deckList: DeckListFeature.State(
                    decks: [deck],
                    isLoading: false
                ),
                path: StackState(),
                isSeeding: false
            )
        ) {
            AppFeature()
        }

        await store.send(.deckList(.deckTapped(deck.id))) {
            $0.path.append(
                .deckDetail(
                    DeckDetailFeature.State(
                        deckID: deck.id,
                        name: deck.name,
                        description: deck.description
                    )
                )
            )
        }

        let deckDetailID = try #require(store.state.path.ids.last)
        await store.send(.path(.element(id: deckDetailID, action: .deckDetail(.viewEntriesTapped)))) {
            $0.path.append(
                .entryList(
                    EntryListFeature.State(
                        deckID: deck.id,
                        deckName: deck.name
                    )
                )
            )
        }
    }

    @Test func appFeatureSeedsThenLoadsDecks() async throws {
        let persistence = try PersistenceClient.inMemory()
        let store = TestStore(initialState: AppFeature.State()) {
            AppFeature()
        } withDependencies: {
            $0.persistence = persistence
            $0.date = .constant(.now)
        }
        store.exhaustivity = .off

        await store.send(.onAppear)
        await store.receive(\.seedingComplete) {
            $0.isSeeding = false
        }
        await store.receive(\.deckList.onAppear)

        let expectedDecks = try await persistence.actor.fetchDeckSummaries()
        await store.receive(\.deckList.decksLoaded) {
            $0.deckList.decks = expectedDecks
            $0.deckList.isLoading = false
        }
    }

    @Test func llmClientMapsProviderErrorsExplicitly() {
        #expect(LLMClient.mapProviderError(.unavailable) == .llmUnavailable)
        #expect(LLMClient.mapProviderError(.generationFailed("request timeout")) == .llmTimeout)
        #expect(LLMClient.mapProviderError(.generationFailed("decoder failed")) == .llmFailed("decoder failed"))
        #expect(
            LLMClient.mapProviderError(.semanticMatchFailed("not supported"))
                == .llmFailed("not supported")
        )
    }

    @Test func appLevelFailureSetsToastMessage() async throws {
        let store = TestStore(
            initialState: AppFeature.State(isSeeding: false)
        ) {
            AppFeature()
        }

        await store.send(
            .dailyProgressRefreshFailed("Couldn't refresh today's progress. Pull to retry.")
        ) {
            $0.toastMessage = "Couldn't refresh today's progress. Pull to retry."
        }
    }

    @Test func milestoneUsesStreakFeedbackPath() async throws {
        let recorder = FeedbackRecorder()
        let persistence = try await makeSeededPersistence()

        let store = TestStore(
            initialState: AppFeature.State(isSeeding: false)
        ) {
            AppFeature()
        } withDependencies: {
            $0.persistence = persistence
            $0.feedbackClient = FeedbackClient(
                playCorrect: {},
                playIncorrect: {},
                playStreakMilestone: { await recorder.record("streak") },
                playButtonPress: {}
            )
        }

        await store.send(.milestoneDetected(7)) {
            $0.showingMilestone = 7
        }

        #expect(await recorder.snapshot() == ["streak"])
    }

    @Test func milestoneShowsToastWhenPreferencesAreCorrupted() async throws {
        let container = try ModelContainerSetup.makeInMemoryContainer()
        let persistence = PersistenceClient(actor: PersistenceActor(modelContainer: container))
        try await persistence.actor.seedIfNeeded()

        let profileFetch = FetchDescriptor<UserProfileModel>()
        let profile = try #require(try container.mainContext.fetch(profileFetch).first)
        profile.preferencesJSON = "{bad json"
        try container.mainContext.save()

        let store = TestStore(
            initialState: AppFeature.State(isSeeding: false)
        ) {
            AppFeature()
        } withDependencies: {
            $0.persistence = persistence
            $0.feedbackClient = FeedbackClient(
                playCorrect: {},
                playIncorrect: {},
                playStreakMilestone: {},
                playButtonPress: {}
            )
        }

        await store.send(.milestoneDetected(7)) {
            $0.showingMilestone = 7
        }
        await store.receive(\.runtimePreferencesFailed) {
            $0.toastMessage = "Couldn't load settings. Milestone feedback is unavailable."
        }
    }

    @Test func reviewDismissPersistsZeroXPSessionBeforeRefreshingProgress() async throws {
        let persistence = try await makeSeededPersistence()
        let deck = try #require(try await persistence.actor.fetchDeckSummaries().first)
        let cardID = try #require(
            try await persistence.actor.fetchCardSnapshots(deckID: deck.id, now: .now, limit: 1).first?.id
        )
        let today = Date(timeIntervalSinceReferenceDate: 0)

        var path = StackState<AppFeature.Path.State>()
        path.append(.reviewSession(
            makeCompletedReviewState(
                deckID: deck.id,
                deckName: deck.name,
                cardID: cardID,
                totalXP: 0,
                totalAnswered: 3
            )
        ))

        let reviewID = try #require(path.ids.last)
        let store = TestStore(
            initialState: AppFeature.State(
                deckList: DeckListFeature.State(decks: [deck], isLoading: false),
                path: path,
                isSeeding: false
            )
        ) {
            AppFeature()
        } withDependencies: {
            $0.persistence = persistence
            $0.date = .constant(today)
        }
        store.exhaustivity = .off

        await store.send(.path(.element(id: reviewID, action: .reviewSession(.dismissTapped)))) {
            _ = $0.path.popLast()
            $0.showingRepairOffer = false
        }
        await store.receive(\.refreshDailyProgress)

        let record = try #require(
            try await persistence.actor.fetchDayRecordSnapshots(
                from: streakDateString(for: today),
                to: streakDateString(for: today)
            ).first
        )
        #expect(record.xpEarned == 0)
        #expect(record.cardsReviewed == 3)
        let progress = try await persistence.actor.fetchDailyProgress(todayDateString: streakDateString(for: today))
        #expect(progress.todayXP == 0)
    }

    @Test func repairSessionDismissRepairsMissedDayWhenRequirementMet() async throws {
        let persistence = try await makeSeededPersistence()
        let deck = try #require(try await persistence.actor.fetchDeckSummaries().first)
        let cardID = try #require(
            try await persistence.actor.fetchCardSnapshots(deckID: deck.id, now: .now, limit: 1).first?.id
        )
        let todayComponents = DateComponents(calendar: .current, year: 2026, month: 4, day: 13, hour: 12)
        let today = try #require(todayComponents.date)
        let missedDate = "2026-04-12"

        _ = try await persistence.actor.accumulateSessionResult(
            dateString: "2026-04-11",
            xpEarned: 15,
            cardsReviewed: 5
        )

        var path = StackState<AppFeature.Path.State>()
        path.append(.reviewSession(
            makeCompletedReviewState(
                deckID: deck.id,
                deckName: deck.name,
                cardID: cardID,
                totalXP: 30,
                totalAnswered: 5
            )
        ))

        let reviewID = try #require(path.ids.last)
        var state = AppFeature.State(
            deckList: DeckListFeature.State(decks: [deck], isLoading: false),
            path: path,
            isSeeding: false
        )
        state.activeRepair = RepairEligibility(
            isEligible: true,
            missedDateString: missedDate,
            repairsUsedLast30Days: 0,
            requiredXP: 30
        )
        state.repairEligibility = state.activeRepair

        let store = TestStore(initialState: state) {
            AppFeature()
        } withDependencies: {
            $0.persistence = persistence
            $0.date = .constant(today)
        }
        store.exhaustivity = .off

        await store.send(.path(.element(id: reviewID, action: .reviewSession(.dismissTapped)))) {
            _ = $0.path.popLast()
            $0.activeRepair = nil
            $0.showingRepairOffer = false
        }
        await store.receive(\.refreshDailyProgress)

        let repaired = try #require(
            try await persistence.actor.fetchDayRecordSnapshots(from: missedDate, to: missedDate).first
        )
        #expect(repaired.goalMet == true)
        #expect(repaired.repaired == true)
    }
}
