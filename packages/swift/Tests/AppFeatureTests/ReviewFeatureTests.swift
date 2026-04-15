import AppFeature
import ComposableArchitecture
import Core
import Foundation
import Models
import Persistence
import Scheduler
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

private struct SchedulerSpy: SchedulerProtocol {
    let ratings: LockIsolated<[Rating]>

    func schedule(cardState: CardState, rating: Rating, now: Date) -> SchedulingOutput {
        ratings.withValue { $0.append(rating) }
        return SchedulingOutput(cardState: cardState)
    }
}

@Suite("ReviewFeature")
@MainActor
struct ReviewFeatureTests {

    // MARK: - Helpers

    private func makeSeededPersistence() async throws -> PersistenceClient {
        let persistence = try PersistenceClient.inMemory()
        try await persistence.actor.seedIfNeeded()
        return persistence
    }

    // MARK: - Session loading

    @Test("Session loads cards from persistence")
    func sessionLoads() async throws {
        let persistence = try await makeSeededPersistence()
        let deck = try #require(try await persistence.actor.fetchDeckSummaries().first)
        let cards = try await persistence.actor.fetchCardSnapshots(deckID: deck.id, now: .now, limit: 20)
        let reviewCards = cards.prefix(3).map { snapshot in
            ReviewCard(
                id: snapshot.id,
                prompt: [PromptItem(label: "test", value: "test", modality: .text)],
                responseMode: .recall,
                expectedAnswer: "test",
                xpValue: 0.25,
                templateName: "Test",
                cardState: snapshot.cardState,
                evaluatorConfig: snapshot.evaluatorConfig
            )
        }

        let store = TestStore(
            initialState: ReviewFeature.State(deckID: deck.id, deckName: deck.name)
        ) {
            ReviewFeature()
        } withDependencies: {
            $0.persistence = persistence
            $0.date = .constant(.now)
            let captured = reviewCards
            $0.reviewSession = ReviewSessionClient { _, _, _ in
                Array(captured)
            }
        }

        await store.send(.onAppear)
        await store.receive(\.preferencesLoaded) {
            $0.preferences = UserPreferences()
            $0.autoplayAudio = true
        }
        await store.receive(\.sessionLoaded) {
            $0.cards = Array(reviewCards)
            $0.isLoading = false
        }
    }

    @Test("Session load failure shows error")
    func sessionLoadFailure() async throws {
        let persistence = try await makeSeededPersistence()
        let deck = try #require(try await persistence.actor.fetchDeckSummaries().first)

        let store = TestStore(
            initialState: ReviewFeature.State(deckID: deck.id, deckName: deck.name)
        ) {
            ReviewFeature()
        } withDependencies: {
            $0.persistence = persistence
            $0.date = .constant(.now)
            $0.reviewSession = ReviewSessionClient { _, _, _ in
                throw PersistenceError.notFound
            }
        }

        await store.send(.onAppear)
        await store.receive(\.preferencesLoaded) {
            $0.preferences = UserPreferences()
            $0.autoplayAudio = true
        }
        await store.receive(\.sessionLoadFailed) {
            $0.isLoading = false
            $0.loadError = PersistenceError.notFound.localizedDescription
        }
    }

    @Test("Corrupted preferences fail session load explicitly")
    func corruptedPreferencesFailSessionLoad() async throws {
        let container = try ModelContainerSetup.makeInMemoryContainer()
        let persistence = PersistenceClient(actor: PersistenceActor(modelContainer: container))
        try await persistence.actor.seedIfNeeded()

        let profileFetch = FetchDescriptor<UserProfileModel>()
        let profile = try #require(try container.mainContext.fetch(profileFetch).first)
        profile.preferencesJSON = "{bad json"
        try container.mainContext.save()

        let deck = try #require(try await persistence.actor.fetchDeckSummaries().first)

        let store = TestStore(
            initialState: ReviewFeature.State(deckID: deck.id, deckName: deck.name)
        ) {
            ReviewFeature()
        } withDependencies: {
            $0.persistence = persistence
            $0.date = .constant(.now)
        }

        await store.send(.onAppear)
        await store.receive(\.sessionLoadFailed) {
            $0.isLoading = false
            $0.loadError = "Saved settings are corrupted. Open Settings to restore defaults."
        }
    }

    // MARK: - Recall mode

    @Test("Recall correct: grade correct, XP earned")
    func recallCorrect() async throws {
        let persistence = try await makeSeededPersistence()
        let deck = try #require(try await persistence.actor.fetchDeckSummaries().first)
        let snapshots = try await persistence.actor.fetchCardSnapshots(deckID: deck.id, now: .now, limit: 1)
        let snapshot = try #require(snapshots.first)

        let card = ReviewCard(
            id: snapshot.id,
            prompt: [PromptItem(label: "definition", value: "Extremely large", modality: .text)],
            responseMode: .recall,
            expectedAnswer: "enormous",
            xpValue: 0.25,
            templateName: "Recall",
            cardState: snapshot.cardState,
            evaluatorConfig: EvaluatorConfig(evaluatorChain: [.selfGraded])
        )

        var initialState = ReviewFeature.State(deckID: deck.id, deckName: "Test")
        initialState.cards = [card]
        initialState.isLoading = false

        let testClock = TestClock()

        let store = TestStore(initialState: initialState) {
            ReviewFeature()
        } withDependencies: {
            $0.persistence = persistence
            $0.date = .constant(.now)
            $0.continuousClock = testClock
        }

        await store.send(.recallTapped(correct: true)) {
            $0.isEvaluating = true
        }

        let expectedGrade = Grade(correct: true, score: 1.0, feedback: "Correct!", confidence: 1.0)
        await store.receive(\.evaluated) {
            $0.currentGrade = expectedGrade
            $0.showingFeedback = true
            $0.isEvaluating = false
        }

        await store.receive(\.persistCompleted) {
            $0.totalAnswered = 1
            $0.totalXP = 0.25
            $0.correctCount = 1
            $0.canAdvanceFromFeedback = true
        }

        await testClock.advance(by: .seconds(1.2))
        await store.receive(\.feedbackTimerFired) {
            $0.showingFeedback = false
            $0.currentGrade = nil
            $0.canAdvanceFromFeedback = false
            $0.selectedOption = nil
            $0.currentIndex = 1
        }
    }

    @Test("Recall action fires button-press feedback before grading")
    func recallActionFiresButtonPressFeedback() async throws {
        let persistence = try await makeSeededPersistence()
        let deck = try #require(try await persistence.actor.fetchDeckSummaries().first)
        let snapshots = try await persistence.actor.fetchCardSnapshots(deckID: deck.id, now: .now, limit: 1)
        let snapshot = try #require(snapshots.first)
        let recorder = FeedbackRecorder()

        let card = ReviewCard(
            id: snapshot.id,
            prompt: [PromptItem(label: "definition", value: "Extremely large", modality: .text)],
            responseMode: .recall,
            expectedAnswer: "enormous",
            xpValue: 0.25,
            templateName: "Recall",
            cardState: snapshot.cardState,
            evaluatorConfig: EvaluatorConfig(evaluatorChain: [.selfGraded])
        )

        var initialState = ReviewFeature.State(deckID: deck.id, deckName: "Test")
        initialState.cards = [card]
        initialState.isLoading = false

        let testClock = TestClock()

        let store = TestStore(initialState: initialState) {
            ReviewFeature()
        } withDependencies: {
            $0.persistence = persistence
            $0.date = .constant(.now)
            $0.continuousClock = testClock
            $0.feedbackClient = FeedbackClient(
                playCorrect: {},
                playIncorrect: {},
                playStreakMilestone: {},
                playButtonPress: { await recorder.record("button") }
            )
        }

        await store.send(.recallTapped(correct: true)) {
            $0.isEvaluating = true
        }
        await store.receive(\.evaluated) {
            $0.currentGrade = Grade(correct: true, score: 1.0, feedback: "Correct!", confidence: 1.0)
            $0.showingFeedback = true
            $0.isEvaluating = false
        }
        await store.receive(\.persistCompleted) {
            $0.totalAnswered = 1
            $0.totalXP = 0.25
            $0.correctCount = 1
            $0.canAdvanceFromFeedback = true
        }

        #expect(await recorder.snapshot() == ["button"])

        await testClock.advance(by: .seconds(1.2))
        await store.receive(\.feedbackTimerFired) {
            $0.totalAnswered = 1
            $0.totalXP = 0.25
            $0.correctCount = 1
            $0.currentGrade = nil
            $0.showingFeedback = false
            $0.canAdvanceFromFeedback = false
            $0.currentIndex = 1
        }
    }

    @Test("Recall incorrect: grade incorrect, 0 XP")
    func recallIncorrect() async throws {
        let persistence = try await makeSeededPersistence()
        let deck = try #require(try await persistence.actor.fetchDeckSummaries().first)
        let snapshots = try await persistence.actor.fetchCardSnapshots(deckID: deck.id, now: .now, limit: 1)
        let snapshot = try #require(snapshots.first)

        let card = ReviewCard(
            id: snapshot.id,
            prompt: [PromptItem(label: "definition", value: "Extremely large", modality: .text)],
            responseMode: .recall,
            expectedAnswer: "enormous",
            xpValue: 0.25,
            templateName: "Recall",
            cardState: snapshot.cardState,
            evaluatorConfig: EvaluatorConfig(evaluatorChain: [.selfGraded])
        )

        var initialState = ReviewFeature.State(deckID: deck.id, deckName: "Test")
        initialState.cards = [card]
        initialState.isLoading = false

        let testClock = TestClock()

        let store = TestStore(initialState: initialState) {
            ReviewFeature()
        } withDependencies: {
            $0.persistence = persistence
            $0.date = .constant(.now)
            $0.continuousClock = testClock
        }

        await store.send(.recallTapped(correct: false)) {
            $0.isEvaluating = true
        }

        await store.receive(\.evaluated) {
            $0.currentGrade = Grade(
                correct: false, score: 0.0,
                feedback: "The answer is 'enormous'.", confidence: 1.0
            )
            $0.showingFeedback = true
            $0.isEvaluating = false
        }

        await store.receive(\.persistCompleted) {
            $0.totalAnswered = 1
            $0.totalXP = 0.0
            $0.correctCount = 0
            $0.canAdvanceFromFeedback = true
        }

        await testClock.advance(by: .seconds(1.2))
        await store.receive(\.feedbackTimerFired) {
            $0.showingFeedback = false
            $0.currentGrade = nil
            $0.canAdvanceFromFeedback = false
            $0.selectedOption = nil
            $0.currentIndex = 1
        }
    }

    @Test("Persist completed fires correct feedback path")
    func persistCompletedFiresCorrectFeedback() async throws {
        let persistence = try await makeSeededPersistence()
        let deck = try #require(try await persistence.actor.fetchDeckSummaries().first)
        let recorder = FeedbackRecorder()
        let testClock = TestClock()

        let store = TestStore(
            initialState: ReviewFeature.State(deckID: deck.id, deckName: deck.name)
        ) {
            ReviewFeature()
        } withDependencies: {
            $0.persistence = persistence
            $0.continuousClock = testClock
            $0.feedbackClient = FeedbackClient(
                playCorrect: { await recorder.record("correct") },
                playIncorrect: { await recorder.record("incorrect") },
                playStreakMilestone: { await recorder.record("streak") },
                playButtonPress: { await recorder.record("button") }
            )
        }

        await store.send(.persistCompleted(correct: true, xpEarned: 1.0)) {
            $0.totalAnswered = 1
            $0.totalXP = 1.0
            $0.correctCount = 1
            $0.canAdvanceFromFeedback = true
        }

        #expect(await recorder.snapshot() == ["correct"])

        await testClock.advance(by: .seconds(1.2))
        await store.receive(\.feedbackTimerFired) {
            $0.totalAnswered = 1
            $0.totalXP = 1.0
            $0.correctCount = 1
            $0.canAdvanceFromFeedback = false
            $0.currentIndex = 1
        }
    }

    @Test("Persist completed fires incorrect feedback path")
    func persistCompletedFiresIncorrectFeedback() async throws {
        let persistence = try await makeSeededPersistence()
        let deck = try #require(try await persistence.actor.fetchDeckSummaries().first)
        let recorder = FeedbackRecorder()
        let testClock = TestClock()

        let store = TestStore(
            initialState: ReviewFeature.State(deckID: deck.id, deckName: deck.name)
        ) {
            ReviewFeature()
        } withDependencies: {
            $0.persistence = persistence
            $0.continuousClock = testClock
            $0.feedbackClient = FeedbackClient(
                playCorrect: { await recorder.record("correct") },
                playIncorrect: { await recorder.record("incorrect") },
                playStreakMilestone: { await recorder.record("streak") },
                playButtonPress: { await recorder.record("button") }
            )
        }

        await store.send(.persistCompleted(correct: false, xpEarned: 0)) {
            $0.totalAnswered = 1
            $0.totalXP = 0
            $0.correctCount = 0
            $0.canAdvanceFromFeedback = true
        }

        #expect(await recorder.snapshot() == ["incorrect"])

        await testClock.advance(by: .seconds(1.2))
        await store.receive(\.feedbackTimerFired) {
            $0.totalAnswered = 1
            $0.totalXP = 0
            $0.correctCount = 0
            $0.canAdvanceFromFeedback = false
            $0.currentIndex = 1
        }
    }

    @Test("Recall mode schedules Got it as Good and Missed as Again")
    func recallUsesExplicitBinaryRatings() async throws {
        let persistence = try await makeSeededPersistence()
        let deck = try #require(try await persistence.actor.fetchDeckSummaries().first)
        let snapshots = try await persistence.actor.fetchCardSnapshots(deckID: deck.id, now: .now, limit: 2)
        guard snapshots.count >= 2 else { return }

        let cards = snapshots.prefix(2).map { snapshot in
            ReviewCard(
                id: snapshot.id,
                prompt: [PromptItem(label: "definition", value: "Test", modality: .text)],
                responseMode: .recall,
                expectedAnswer: "test",
                xpValue: 0.25,
                templateName: "Recall",
                cardState: snapshot.cardState,
                evaluatorConfig: EvaluatorConfig(evaluatorChain: [.selfGraded])
            )
        }

        var initialState = ReviewFeature.State(deckID: deck.id, deckName: "Test")
        initialState.cards = cards
        initialState.isLoading = false

        let recordedRatings = LockIsolated<[Rating]>([])
        let testClock = TestClock()

        let store = TestStore(initialState: initialState) {
            ReviewFeature()
        } withDependencies: {
            $0.persistence = persistence
            $0.scheduler = ScaffoldedScheduler(wrapping: SchedulerSpy(ratings: recordedRatings))
            $0.date = .constant(.now)
            $0.continuousClock = testClock
        }

        await store.send(.recallTapped(correct: true)) {
            $0.isEvaluating = true
        }
        await store.receive(\.evaluated) {
            $0.currentGrade = Grade(correct: true, score: 1.0, feedback: "Correct!", confidence: 1.0)
            $0.showingFeedback = true
            $0.isEvaluating = false
        }
        await store.receive(\.persistCompleted) {
            $0.totalAnswered = 1
            $0.totalXP = 0.25
            $0.correctCount = 1
            $0.canAdvanceFromFeedback = true
        }
        await testClock.advance(by: .seconds(1.2))
        await store.receive(\.feedbackTimerFired) {
            $0.showingFeedback = false
            $0.currentGrade = nil
            $0.canAdvanceFromFeedback = false
            $0.selectedOption = nil
            $0.currentIndex = 1
        }

        await store.send(.recallTapped(correct: false)) {
            $0.isEvaluating = true
        }
        await store.receive(\.evaluated) {
            $0.currentGrade = Grade(
                correct: false,
                score: 0.0,
                feedback: "The answer is 'test'.",
                confidence: 1.0
            )
            $0.showingFeedback = true
            $0.isEvaluating = false
        }
        await store.receive(\.persistCompleted) {
            $0.totalAnswered = 2
            $0.totalXP = 0.25
            $0.correctCount = 1
            $0.canAdvanceFromFeedback = true
        }
        await testClock.advance(by: .seconds(1.2))
        await store.receive(\.feedbackTimerFired) {
            $0.showingFeedback = false
            $0.currentGrade = nil
            $0.canAdvanceFromFeedback = false
            $0.selectedOption = nil
            $0.currentIndex = 2
        }

        #expect(recordedRatings.value == [.good, .again])
    }

    // MARK: - Select mode

    @Test("Select correct answer grades correctly")
    func selectCorrect() async throws {
        let persistence = try await makeSeededPersistence()
        let deck = try #require(try await persistence.actor.fetchDeckSummaries().first)
        let snapshots = try await persistence.actor.fetchCardSnapshots(deckID: deck.id, now: .now, limit: 1)
        let snapshot = try #require(snapshots.first)

        let card = ReviewCard(
            id: snapshot.id,
            prompt: [PromptItem(label: "definition", value: "Extremely large", modality: .text)],
            responseMode: .select,
            expectedAnswer: "enormous",
            xpValue: 0.25,
            templateName: "Recall",
            distractors: ["tiny", "medium", "small"],
            cardState: snapshot.cardState,
            evaluatorConfig: EvaluatorConfig(evaluatorChain: [.exactMatch])
        )

        var initialState = ReviewFeature.State(deckID: deck.id, deckName: "Test")
        initialState.cards = [card]
        initialState.isLoading = false

        let testClock = TestClock()

        let store = TestStore(initialState: initialState) {
            ReviewFeature()
        } withDependencies: {
            $0.persistence = persistence
            $0.date = .constant(.now)
            $0.continuousClock = testClock
        }

        await store.send(.optionSelected("enormous")) {
            $0.selectedOption = "enormous"
        }

        await store.send(.submitTapped) {
            $0.isEvaluating = true
        }

        await store.receive(\.evaluated) {
            $0.currentGrade = Grade(correct: true, score: 1.0, feedback: "Correct!", confidence: 1.0)
            $0.showingFeedback = true
            $0.isEvaluating = false
        }
        await store.receive(\.persistCompleted) {
            $0.totalAnswered = 1
            $0.totalXP = 0.25
            $0.correctCount = 1
            $0.canAdvanceFromFeedback = true
        }

        await testClock.advance(by: .seconds(1.2))
        await store.receive(\.feedbackTimerFired) {
            $0.showingFeedback = false
            $0.currentGrade = nil
            $0.canAdvanceFromFeedback = false
            $0.selectedOption = nil
            $0.currentIndex = 1
        }
    }

    @Test("Select wrong answer grades incorrect")
    func selectWrong() async throws {
        let persistence = try await makeSeededPersistence()
        let deck = try #require(try await persistence.actor.fetchDeckSummaries().first)
        let snapshots = try await persistence.actor.fetchCardSnapshots(deckID: deck.id, now: .now, limit: 1)
        let snapshot = try #require(snapshots.first)

        let card = ReviewCard(
            id: snapshot.id,
            prompt: [PromptItem(label: "definition", value: "Extremely large", modality: .text)],
            responseMode: .select,
            expectedAnswer: "enormous",
            xpValue: 0.25,
            templateName: "Recall",
            distractors: ["tiny", "medium", "small"],
            cardState: snapshot.cardState,
            evaluatorConfig: EvaluatorConfig(evaluatorChain: [.exactMatch])
        )

        var initialState = ReviewFeature.State(deckID: deck.id, deckName: "Test")
        initialState.cards = [card]
        initialState.isLoading = false

        let testClock = TestClock()

        let store = TestStore(initialState: initialState) {
            ReviewFeature()
        } withDependencies: {
            $0.persistence = persistence
            $0.date = .constant(.now)
            $0.continuousClock = testClock
        }

        await store.send(.optionSelected("tiny")) {
            $0.selectedOption = "tiny"
        }

        await store.send(.submitTapped) {
            $0.isEvaluating = true
        }

        await store.receive(\.evaluated) {
            $0.currentGrade = Grade(
                correct: false, score: 0.0,
                feedback: "The answer is 'enormous'.", confidence: 1.0
            )
            $0.showingFeedback = true
            $0.isEvaluating = false
        }
        await store.receive(\.persistCompleted) {
            $0.totalAnswered = 1
            $0.totalXP = 0.0
            $0.correctCount = 0
            $0.canAdvanceFromFeedback = true
        }

        await testClock.advance(by: .seconds(1.2))
        await store.receive(\.feedbackTimerFired) {
            $0.showingFeedback = false
            $0.currentGrade = nil
            $0.canAdvanceFromFeedback = false
            $0.selectedOption = nil
            $0.currentIndex = 1
        }
    }

    @Test("Select mode uses the card evaluator config")
    func selectUsesCardEvaluatorConfig() async throws {
        let persistence = try await makeSeededPersistence()
        let deck = try #require(try await persistence.actor.fetchDeckSummaries().first)
        let snapshot = try #require(
            try await persistence.actor.fetchCardSnapshots(deckID: deck.id, now: .now, limit: 1).first
        )

        let expectedConfig = EvaluatorConfig(
            evaluatorChain: [.exactMatch, .fuzzyMatch],
            fuzzyThreshold: 0.42
        )
        let card = ReviewCard(
            id: snapshot.id,
            prompt: [PromptItem(label: "definition", value: "Extremely large", modality: .text)],
            responseMode: .select,
            expectedAnswer: "enormous",
            xpValue: 0.25,
            templateName: "Recall",
            distractors: ["tiny", "medium", "small"],
            cardState: snapshot.cardState,
            evaluatorConfig: expectedConfig
        )

        var initialState = ReviewFeature.State(deckID: deck.id, deckName: "Test")
        initialState.cards = [card]
        initialState.isLoading = false

        let receivedConfig = LockIsolated<EvaluatorConfig?>(nil)
        let testClock = TestClock()

        let store = TestStore(initialState: initialState) {
            ReviewFeature()
        } withDependencies: {
            $0.persistence = persistence
            $0.date = .constant(.now)
            $0.continuousClock = testClock
            $0.evaluator = EvaluatorClient { expected, response, context, config in
                receivedConfig.setValue(config)
                #expect(expected == "enormous")
                #expect(response == "enormous")
                #expect(context.targetTerm == "enormous")
                return Grade(correct: true, score: 1.0, feedback: "Correct!", confidence: 1.0)
            }
        }

        await store.send(.optionSelected("enormous")) {
            $0.selectedOption = "enormous"
        }
        await store.send(.submitTapped) {
            $0.isEvaluating = true
        }
        await store.receive(\.evaluated) {
            $0.currentGrade = Grade(correct: true, score: 1.0, feedback: "Correct!", confidence: 1.0)
            $0.showingFeedback = true
            $0.isEvaluating = false
        }
        await store.receive(\.persistCompleted) {
            $0.totalAnswered = 1
            $0.totalXP = 0.25
            $0.correctCount = 1
            $0.canAdvanceFromFeedback = true
        }
        await testClock.advance(by: .seconds(1.2))
        await store.receive(\.feedbackTimerFired) {
            $0.showingFeedback = false
            $0.currentGrade = nil
            $0.canAdvanceFromFeedback = false
            $0.selectedOption = nil
            $0.currentIndex = 1
        }

        #expect(receivedConfig.value == expectedConfig)
    }

    // MARK: - Session flow

    @Test("Session completes after answering all cards")
    func sessionCompletes() async throws {
        let persistence = try await makeSeededPersistence()
        let deck = try #require(try await persistence.actor.fetchDeckSummaries().first)
        let snapshots = try await persistence.actor.fetchCardSnapshots(deckID: deck.id, now: .now, limit: 1)
        let snapshot = try #require(snapshots.first)

        let card = ReviewCard(
            id: snapshot.id,
            prompt: [PromptItem(label: "definition", value: "Test", modality: .text)],
            responseMode: .recall,
            expectedAnswer: "test",
            xpValue: 0.5,
            templateName: "Recall",
            cardState: snapshot.cardState,
            evaluatorConfig: EvaluatorConfig(evaluatorChain: [.selfGraded])
        )

        var initialState = ReviewFeature.State(deckID: deck.id, deckName: "Test")
        initialState.cards = [card]
        initialState.isLoading = false

        let testClock = TestClock()

        let store = TestStore(initialState: initialState) {
            ReviewFeature()
        } withDependencies: {
            $0.persistence = persistence
            $0.date = .constant(.now)
            $0.continuousClock = testClock
        }

        await store.send(.recallTapped(correct: true)) {
            $0.isEvaluating = true
        }

        await store.receive(\.evaluated) {
            $0.currentGrade = Grade(correct: true, score: 1.0, feedback: "Correct!", confidence: 1.0)
            $0.showingFeedback = true
            $0.isEvaluating = false
        }
        await store.receive(\.persistCompleted) {
            $0.totalAnswered = 1
            $0.totalXP = 0.5
            $0.correctCount = 1
            $0.canAdvanceFromFeedback = true
        }

        await testClock.advance(by: .seconds(1.2))
        await store.receive(\.feedbackTimerFired) {
            $0.showingFeedback = false
            $0.currentGrade = nil
            $0.canAdvanceFromFeedback = false
            $0.selectedOption = nil
            $0.currentIndex = 1
        }

        // Now isSessionComplete should be true
        #expect(store.state.isSessionComplete)
    }

    @Test("XP accumulates across multiple cards")
    func xpAccumulation() async throws {
        let persistence = try await makeSeededPersistence()
        let deck = try #require(try await persistence.actor.fetchDeckSummaries().first)
        let snapshots = try await persistence.actor.fetchCardSnapshots(deckID: deck.id, now: .now, limit: 2)
        guard snapshots.count >= 2 else { return }

        let cards = snapshots.prefix(2).map { snapshot in
            ReviewCard(
                id: snapshot.id,
                prompt: [PromptItem(label: "test", value: "test", modality: .text)],
                responseMode: .recall,
                expectedAnswer: "test",
                xpValue: 0.5,
                templateName: "Recall",
                cardState: snapshot.cardState,
                evaluatorConfig: EvaluatorConfig(evaluatorChain: [.selfGraded])
            )
        }

        var initialState = ReviewFeature.State(deckID: deck.id, deckName: "Test")
        initialState.cards = cards
        initialState.isLoading = false

        let testClock = TestClock()

        let store = TestStore(initialState: initialState) {
            ReviewFeature()
        } withDependencies: {
            $0.persistence = persistence
            $0.date = .constant(.now)
            $0.continuousClock = testClock
        }

        // Answer first card correctly
        await store.send(.recallTapped(correct: true)) {
            $0.isEvaluating = true
        }
        await store.receive(\.evaluated) {
            $0.currentGrade = Grade(correct: true, score: 1.0, feedback: "Correct!", confidence: 1.0)
            $0.showingFeedback = true
            $0.isEvaluating = false
        }
        await store.receive(\.persistCompleted) {
            $0.totalAnswered = 1
            $0.totalXP = 0.5
            $0.correctCount = 1
            $0.canAdvanceFromFeedback = true
        }
        await testClock.advance(by: .seconds(1.2))
        await store.receive(\.feedbackTimerFired) {
            $0.showingFeedback = false
            $0.currentGrade = nil
            $0.canAdvanceFromFeedback = false
            $0.selectedOption = nil
            $0.currentIndex = 1
        }

        // Answer second card correctly
        await store.send(.recallTapped(correct: true)) {
            $0.isEvaluating = true
        }
        await store.receive(\.evaluated) {
            $0.currentGrade = Grade(correct: true, score: 1.0, feedback: "Correct!", confidence: 1.0)
            $0.showingFeedback = true
            $0.isEvaluating = false
        }
        await store.receive(\.persistCompleted) {
            $0.totalAnswered = 2
            $0.totalXP = 1.0
            $0.correctCount = 2
            $0.canAdvanceFromFeedback = true
        }
        await testClock.advance(by: .seconds(1.2))
        await store.receive(\.feedbackTimerFired) {
            $0.showingFeedback = false
            $0.currentGrade = nil
            $0.canAdvanceFromFeedback = false
            $0.selectedOption = nil
            $0.currentIndex = 2
        }

        #expect(store.state.totalXP == 1.0)
        #expect(store.state.isSessionComplete)
    }

    // MARK: - Navigation

    @Test("Dismiss action is handled")
    func dismissAction() async throws {
        let persistence = try await makeSeededPersistence()
        let deck = try #require(try await persistence.actor.fetchDeckSummaries().first)

        var initialState = ReviewFeature.State(deckID: deck.id, deckName: "Test")
        initialState.isLoading = false
        initialState.cards = []

        let store = TestStore(initialState: initialState) {
            ReviewFeature()
        } withDependencies: {
            $0.persistence = persistence
        }

        await store.send(.dismissTapped)
        // No state change — parent handles the pop
    }

    @Test("Next card manually advances past feedback")
    func nextCardManualAdvance() async throws {
        let persistence = try await makeSeededPersistence()
        let deck = try #require(try await persistence.actor.fetchDeckSummaries().first)
        let snapshots = try await persistence.actor.fetchCardSnapshots(deckID: deck.id, now: .now, limit: 2)
        guard snapshots.count >= 2 else { return }

        let cards = snapshots.prefix(2).map { snapshot in
            ReviewCard(
                id: snapshot.id,
                prompt: [PromptItem(label: "test", value: "test", modality: .text)],
                responseMode: .recall,
                expectedAnswer: "test",
                xpValue: 0.25,
                templateName: "Recall",
                cardState: snapshot.cardState,
                evaluatorConfig: EvaluatorConfig(evaluatorChain: [.selfGraded])
            )
        }

        var initialState = ReviewFeature.State(deckID: deck.id, deckName: "Test")
        initialState.cards = cards
        initialState.isLoading = false
        initialState.showingFeedback = true
        initialState.canAdvanceFromFeedback = true
        initialState.currentGrade = Grade(correct: true, score: 1.0, feedback: "Correct!", confidence: 1.0)

        let store = TestStore(initialState: initialState) {
            ReviewFeature()
        } withDependencies: {
            $0.persistence = persistence
        }

        await store.send(.nextCard) {
            $0.showingFeedback = false
            $0.currentGrade = nil
            $0.canAdvanceFromFeedback = false
            $0.selectedOption = nil
            $0.currentIndex = 1
        }
    }
}
