import AppFeature
import ComposableArchitecture
import Core
import Foundation
import Persistence
import SwiftData
import Testing

@Suite("Compose Review")
@MainActor
struct ComposeReviewTests {

    // MARK: - Helpers

    private func makeSeededPersistence() async throws -> PersistenceClient {
        let persistence = try PersistenceClient.inMemory()
        try await persistence.actor.seedIfNeeded()
        return persistence
    }

    private func makeComposeCard(
        persistence: PersistenceClient,
        deck: DeckSummary
    ) async throws -> ReviewCard {
        // Fetch a card snapshot and build a compose ReviewCard directly.
        // With scaffolding enabled, the session builder maps new cards to select mode,
        // so we construct compose cards manually for these tests.
        let snapshots = try await persistence.actor.fetchCardSnapshots(
            deckID: deck.id, now: .now, limit: 1
        )
        let snapshot = try #require(snapshots.first)
        return ReviewCard(
            id: snapshot.id,
            prompt: [
                PromptItem(label: "word", value: "enormous", modality: .text),
                PromptItem(label: "definition", value: "Extremely large in size", modality: .text)
            ],
            responseMode: .compose,
            expectedAnswer: "enormous",
            xpValue: 1.0,
            templateName: "Use in a Sentence",
            cardState: snapshot.cardState,
            evaluatorConfig: EvaluatorConfig(evaluatorChain: [.llmUsage]),
            scaffoldingState: ScaffoldingState(difficultyLevel: .productiveUse),
            scaffoldingEnabled: true
        )
    }

    private func makeStore(
        deck: DeckSummary,
        cards: [ReviewCard],
        persistence: PersistenceClient,
        testClock: TestClock<Duration> = TestClock(),
        evaluateResult: Grade = Grade(correct: true, score: 0.9, feedback: "Great usage!", confidence: 0.9)
    ) -> TestStore<ReviewFeature.State, ReviewFeature.Action> {
        var initialState = ReviewFeature.State(deckID: deck.id, deckName: "Test")
        initialState.cards = cards
        initialState.isLoading = false

        return TestStore(initialState: initialState) {
            ReviewFeature()
        } withDependencies: {
            $0.persistence = persistence
            $0.date = .constant(.now)
            $0.continuousClock = testClock
            $0.evaluator = EvaluatorClient { _, _, _, _ in
                evaluateResult
            }
        }
    }

    // MARK: - Text changed

    @Test("compositionTextChanged updates state")
    func textChanged() async throws {
        let persistence = try await makeSeededPersistence()
        let deck = try #require(
            try await persistence.actor.fetchDeckSummaries().first { $0.name == "Starter Vocabulary" }
        )
        let card = try await makeComposeCard(persistence: persistence, deck: deck)

        let store = makeStore(deck: deck, cards: [card], persistence: persistence)

        await store.send(.compositionTextChanged("The enormous")) {
            $0.compositionText = "The enormous"
        }

        await store.send(.compositionTextChanged("The enormous elephant")) {
            $0.compositionText = "The enormous elephant"
        }
    }

    // MARK: - Empty submit shows error

    @Test("Submitting empty composition shows error")
    func emptySubmit() async throws {
        let persistence = try await makeSeededPersistence()
        let deck = try #require(
            try await persistence.actor.fetchDeckSummaries().first { $0.name == "Starter Vocabulary" }
        )
        let card = try await makeComposeCard(persistence: persistence, deck: deck)

        let store = makeStore(deck: deck, cards: [card], persistence: persistence)

        await store.send(.compositionSubmitted) {
            $0.interactionErrorMessage = "Write a response to continue."
        }
    }

    // MARK: - Full compose flow

    @Test("Full compose flow: type -> submit -> evaluate -> persist -> next")
    func fullComposeFlow() async throws {
        let persistence = try await makeSeededPersistence()
        let deck = try #require(
            try await persistence.actor.fetchDeckSummaries().first { $0.name == "Starter Vocabulary" }
        )
        let card = try await makeComposeCard(persistence: persistence, deck: deck)

        let testClock = TestClock<Duration>()
        let expectedGrade = Grade(correct: true, score: 0.9, feedback: "Great usage!", confidence: 0.9)
        let store = makeStore(
            deck: deck,
            cards: [card],
            persistence: persistence,
            testClock: testClock,
            evaluateResult: expectedGrade
        )

        // Type a sentence
        await store.send(.compositionTextChanged("The enormous elephant trumpeted.")) {
            $0.compositionText = "The enormous elephant trumpeted."
        }

        // Submit
        await store.send(.compositionSubmitted) {
            $0.isEvaluating = true
        }

        // Evaluated
        await store.receive(\.evaluated) {
            $0.currentGrade = expectedGrade
            $0.showingFeedback = true
            $0.isEvaluating = false
        }

        // Persisted
        await store.receive(\.persistCompleted) {
            $0.totalAnswered = 1
            $0.totalXP = 0.9 // 1.0 xpValue * 0.9 score
            $0.correctCount = 1
            $0.canAdvanceFromFeedback = true
        }

        // Timer fires, advance to next card
        await testClock.advance(by: .seconds(1.2))
        await store.receive(\.feedbackTimerFired) {
            $0.showingFeedback = false
            $0.currentGrade = nil
            $0.canAdvanceFromFeedback = false
            $0.selectedOption = nil
            $0.compositionText = ""
            $0.currentIndex = 1
        }
    }

    // MARK: - Whitespace-only submission

    @Test("Whitespace-only text is treated as empty")
    func whitespaceOnlySubmit() async throws {
        let persistence = try await makeSeededPersistence()
        let deck = try #require(
            try await persistence.actor.fetchDeckSummaries().first { $0.name == "Starter Vocabulary" }
        )
        let card = try await makeComposeCard(persistence: persistence, deck: deck)

        let store = makeStore(deck: deck, cards: [card], persistence: persistence)

        await store.send(.compositionTextChanged("   \n  ")) {
            $0.compositionText = "   \n  "
        }

        await store.send(.compositionSubmitted) {
            $0.interactionErrorMessage = "Write a response to continue."
        }
    }

    @Test("Compose fallback asks for self-grade before scheduling and persistence")
    func composeFallbackSelfGradeFlow() async throws {
        let persistence = try await makeSeededPersistence()
        let deck = try #require(
            try await persistence.actor.fetchDeckSummaries().first { $0.name == "Starter Vocabulary" }
        )
        let card = try await makeComposeCard(persistence: persistence, deck: deck)

        let testClock = TestClock<Duration>()
        let fallbackGrade = Grade(
            correct: false,
            score: 0.0,
            feedback: "We couldn't grade this automatically. The expected answer is '\(card.expectedAnswer)'.",
            confidence: 0.0
        )

        let store = makeStore(
            deck: deck,
            cards: [card],
            persistence: persistence,
            testClock: testClock,
            evaluateResult: fallbackGrade
        )

        await store.send(.compositionTextChanged("The enormous elephant trumpeted.")) {
            $0.compositionText = "The enormous elephant trumpeted."
        }

        await store.send(.compositionSubmitted) {
            $0.isEvaluating = true
        }

        await store.receive(\.evaluated) {
            $0.currentGrade = fallbackGrade
            $0.showingFeedback = true
            $0.isEvaluating = false
            $0.requiresManualSelfGrade = true
            $0.pendingManualUserResponse = .compositionText("The enormous elephant trumpeted.")
        }

        await store.send(.selfGradeSubmitted(true)) {
            $0.requiresManualSelfGrade = false
        }

        let finalGrade = Grade(correct: true, score: 1.0, feedback: "Correct!", confidence: 1.0)
        await store.receive(\.evaluated) {
            $0.currentGrade = finalGrade
            $0.showingFeedback = true
            $0.isEvaluating = false
            $0.pendingManualUserResponse = nil
        }

        await store.receive(\.persistCompleted) {
            $0.totalAnswered = 1
            $0.totalXP = card.xpValue
            $0.correctCount = 1
            $0.canAdvanceFromFeedback = true
        }

        await testClock.advance(by: .seconds(1.2))
        await store.receive(\.feedbackTimerFired) {
            $0.showingFeedback = false
            $0.currentGrade = nil
            $0.canAdvanceFromFeedback = false
            $0.compositionText = ""
            $0.currentIndex = 1
        }
    }
}
