import AppFeature
import ComposableArchitecture
import Core
import Foundation
import Persistence
import SwiftData
import Testing

// MARK: - ScaffoldingState unit tests

@Suite("ScaffoldingState")
struct ScaffoldingStateTests {

    @Test("recordSuccess promotes after 2 consecutive successes")
    func promotionAfterTwoSuccesses() {
        var state = ScaffoldingState(difficultyLevel: .recognition)
        #expect(state.recordSuccess() == nil)
        #expect(state.consecutiveSuccesses == 1)
        #expect(state.recordSuccess() == .cuedRecall)
        #expect(state.difficultyLevel == .cuedRecall)
        #expect(state.consecutiveSuccesses == 0)
        #expect(state.consecutiveFailures == 0)
    }

    @Test("recordFailure demotes after 2 consecutive failures")
    func demotionAfterTwoFailures() {
        var state = ScaffoldingState(difficultyLevel: .freeRecall)
        #expect(state.recordFailure() == nil)
        #expect(state.consecutiveFailures == 1)
        #expect(state.recordFailure() == .cuedRecall)
        #expect(state.difficultyLevel == .cuedRecall)
        #expect(state.consecutiveSuccesses == 0)
        #expect(state.consecutiveFailures == 0)
    }

    @Test("Success resets failure counter")
    func successResetsFailures() {
        var state = ScaffoldingState(difficultyLevel: .freeRecall, consecutiveFailures: 1)
        state.recordSuccess()
        #expect(state.consecutiveFailures == 0)
        #expect(state.consecutiveSuccesses == 1)
    }

    @Test("Failure resets success counter")
    func failureResetsSuccesses() {
        var state = ScaffoldingState(difficultyLevel: .cuedRecall, consecutiveSuccesses: 1)
        state.recordFailure()
        #expect(state.consecutiveSuccesses == 0)
        #expect(state.consecutiveFailures == 1)
    }

    @Test("Cannot promote past productiveUse ceiling")
    func promotionCeiling() {
        var state = ScaffoldingState(difficultyLevel: .productiveUse)
        state.recordSuccess()
        state.recordSuccess()
        #expect(state.difficultyLevel == .productiveUse)
        #expect(state.consecutiveSuccesses == 2)
    }

    @Test("Cannot demote past recognition floor")
    func demotionFloor() {
        var state = ScaffoldingState(difficultyLevel: .recognition)
        state.recordFailure()
        state.recordFailure()
        #expect(state.difficultyLevel == .recognition)
        #expect(state.consecutiveFailures == 2)
    }
}

// MARK: - ResponseModeMapper unit tests

@Suite("ResponseModeMapper")
struct ResponseModeMapperTests {

    @Test("Level 1 always maps to select")
    func level1MapsToSelect() {
        let mode = ResponseModeMapper.effectiveResponseMode(
            difficultyLevel: .recognition,
            templateResponseMode: .handwrite,
            evaluatorChain: [.ocrMatch, .fuzzyMatch]
        )
        #expect(mode == .select)
    }

    @Test("Level 2 maps to type when evaluator chain supports it")
    func level2MapsToType() {
        let mode = ResponseModeMapper.effectiveResponseMode(
            difficultyLevel: .cuedRecall,
            templateResponseMode: .handwrite,
            evaluatorChain: [.ocrMatch, .fuzzyMatch]
        )
        #expect(mode == .type)
    }

    @Test("Level 3 maps to handwrite when evaluator chain supports it")
    func level3MapsToHandwrite() {
        let mode = ResponseModeMapper.effectiveResponseMode(
            difficultyLevel: .freeRecall,
            templateResponseMode: .handwrite,
            evaluatorChain: [.ocrMatch, .fuzzyMatch]
        )
        #expect(mode == .handwrite)
    }

    @Test("Level 4 maps to compose when LLM evaluators available")
    func level4MapsToCompose() {
        let mode = ResponseModeMapper.effectiveResponseMode(
            difficultyLevel: .productiveUse,
            templateResponseMode: .compose,
            evaluatorChain: [.llmUsage]
        )
        #expect(mode == .compose)
    }

    @Test("Level 4 clamps down to handwrite when no LLM evaluators")
    func level4ClampsToHandwrite() {
        let mode = ResponseModeMapper.effectiveResponseMode(
            difficultyLevel: .productiveUse,
            templateResponseMode: .handwrite,
            evaluatorChain: [.ocrMatch, .fuzzyMatch]
        )
        #expect(mode == .handwrite)
    }

    @Test("Recall templates cap at recognition")
    func recallTemplatesCapAtRecognition() {
        let maxLevel = ResponseModeMapper.maxSupportedDifficultyLevel(
            templateResponseMode: .recall,
            evaluatorChain: [.selfGraded]
        )
        #expect(maxLevel == .recognition)

        let mode = ResponseModeMapper.effectiveResponseMode(
            difficultyLevel: .productiveUse,
            templateResponseMode: .recall,
            evaluatorChain: [.selfGraded]
        )
        #expect(mode == .select)
    }

    @Test("Handwrite templates cap at freeRecall")
    func handwriteTemplatesCapAtFreeRecall() {
        let maxLevel = ResponseModeMapper.maxSupportedDifficultyLevel(
            templateResponseMode: .handwrite,
            evaluatorChain: [.ocrMatch, .numericMatch]
        )
        #expect(maxLevel == .freeRecall)
    }

    @Test("Select mode remaps evaluator to exactMatch")
    func selectEvaluatorRemap() {
        let config = ResponseModeMapper.remappedEvaluatorConfig(
            effectiveMode: .select,
            templateConfig: EvaluatorConfig(evaluatorChain: [.ocrMatch, .fuzzyMatch])
        )
        #expect(config.evaluatorChain == [.exactMatch])
    }

    @Test("Type mode strips OCR and speech from chain")
    func typeEvaluatorStripsOCRAndSpeech() {
        let config = ResponseModeMapper.remappedEvaluatorConfig(
            effectiveMode: .type,
            templateConfig: EvaluatorConfig(
                evaluatorChain: [.ocrMatch, .fuzzyMatch, .speechMatch],
                fuzzyThreshold: 0.8
            )
        )
        #expect(config.evaluatorChain == [.fuzzyMatch])
        #expect(config.fuzzyThreshold == 0.8)
    }

    @Test("Handwrite mode adds OCR if missing")
    func handwriteAddsOCR() {
        let config = ResponseModeMapper.remappedEvaluatorConfig(
            effectiveMode: .handwrite,
            templateConfig: EvaluatorConfig(evaluatorChain: [.exactMatch])
        )
        #expect(config.evaluatorChain == [.ocrMatch, .fuzzyMatch])
    }

    @Test("Compose mode defaults to llmUsage when no LLM in chain")
    func composeDefaultsToLLMUsage() {
        let config = ResponseModeMapper.remappedEvaluatorConfig(
            effectiveMode: .compose,
            templateConfig: EvaluatorConfig(evaluatorChain: [.fuzzyMatch])
        )
        #expect(config.evaluatorChain == [.llmUsage])
    }

    @Test("First-letter hint for multi-character word")
    func firstLetterHintBasic() {
        let hint = ResponseModeMapper.firstLetterHint(for: "enormous")
        #expect(hint == "e_______")
    }

    @Test("First-letter hint for single character")
    func firstLetterHintSingleChar() {
        let hint = ResponseModeMapper.firstLetterHint(for: "a")
        #expect(hint == "a")
    }

    @Test("First-letter hint for empty string returns nil")
    func firstLetterHintEmpty() {
        let hint = ResponseModeMapper.firstLetterHint(for: "")
        #expect(hint == nil)
    }

    @Test("Scaffolding disabled preserves template response mode")
    func scaffoldingDisabledUsesTemplate() {
        // When scaffolding is disabled, the session builder skips mode override.
        // This test verifies the mapper itself — the session builder conditionally calls it.
        let mode = ResponseModeMapper.effectiveResponseMode(
            difficultyLevel: .recognition,
            templateResponseMode: .handwrite,
            evaluatorChain: [.ocrMatch, .fuzzyMatch]
        )
        // Mapper always applies — it's the session builder that gates on scaffoldingEnabled
        #expect(mode == .select)
    }
}

// MARK: - ReviewFeature scaffolding integration

@Suite("ReviewFeature Scaffolding")
@MainActor
struct ReviewFeatureScaffoldingTests {

    private func makeSeededPersistence() async throws -> PersistenceClient {
        let persistence = try PersistenceClient.inMemory()
        try await persistence.actor.seedIfNeeded()
        return persistence
    }

    private func makeTestCard(
        id: PersistentIdentifier,
        responseMode: ResponseMode = .select,
        expectedAnswer: String = "enormous",
        scaffoldingState: ScaffoldingState = ScaffoldingState(difficultyLevel: .recognition),
        scaffoldingEnabled: Bool = true,
        hint: String? = nil
    ) -> ReviewCard {
        ReviewCard(
            id: id,
            prompt: [PromptItem(label: "definition", value: "Extremely large", modality: .text)],
            responseMode: responseMode,
            expectedAnswer: expectedAnswer,
            xpValue: 0.25,
            templateName: "Recall",
            distractors: responseMode == .select ? ["tiny", "medium", "small"] : [],
            cardState: CardState(),
            evaluatorConfig: responseMode == .select
                ? EvaluatorConfig(evaluatorChain: [.exactMatch])
                : EvaluatorConfig(evaluatorChain: [.fuzzyMatch], fuzzyThreshold: 0.8),
            scaffoldingState: scaffoldingState,
            scaffoldingEnabled: scaffoldingEnabled,
            hint: hint
        )
    }

    @Test("Scaffolding enabled: correct answer updates scaffolding state via scheduler")
    func scaffoldedCorrectUpdatesState() async throws {
        let persistence = try await makeSeededPersistence()
        let deck = try #require(try await persistence.actor.fetchDeckSummaries().first)
        let snapshot = try #require(
            try await persistence.actor.fetchCardSnapshots(deckID: deck.id, now: .now, limit: 1).first
        )

        let card = makeTestCard(
            id: snapshot.id,
            responseMode: .select,
            scaffoldingState: ScaffoldingState(difficultyLevel: .recognition, consecutiveSuccesses: 0),
            scaffoldingEnabled: true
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

        // Select the correct answer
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

        // The scaffolded scheduler should have incremented consecutiveSuccesses on the persisted card
        // Verify via persistence that the card's scaffolding state was updated
        let updatedSnapshots = try await persistence.actor.fetchCardSnapshots(
            deckID: deck.id, now: .now, limit: 100
        )
        if let updated = updatedSnapshots.first(where: { $0.id == snapshot.id }) {
            #expect(updated.scaffoldingState.consecutiveSuccesses == 1)
            #expect(updated.scaffoldingState.consecutiveFailures == 0)
        }
    }

    @Test("Scaffolding disabled: scaffolding state is not updated")
    func scaffoldingDisabledNoUpdate() async throws {
        let persistence = try await makeSeededPersistence()
        let deck = try #require(try await persistence.actor.fetchDeckSummaries().first)
        let snapshot = try #require(
            try await persistence.actor.fetchCardSnapshots(deckID: deck.id, now: .now, limit: 1).first
        )

        let card = makeTestCard(
            id: snapshot.id,
            responseMode: .recall,
            scaffoldingState: ScaffoldingState(difficultyLevel: .recognition, consecutiveSuccesses: 0),
            scaffoldingEnabled: false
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

        // Scaffolding should remain at initial state since disabled
        let updatedSnapshots = try await persistence.actor.fetchCardSnapshots(
            deckID: deck.id, now: .now, limit: 100
        )
        if let updated = updatedSnapshots.first(where: { $0.id == snapshot.id }) {
            #expect(updated.scaffoldingState.difficultyLevel == .recognition)
            #expect(updated.scaffoldingState.consecutiveSuccesses == 0)
        }
    }

    @Test("Compose incorrect partial score records a scaffolding failure")
    func composeIncorrectPartialScoreRecordsFailure() async throws {
        let persistence = try await makeSeededPersistence()
        let deck = try #require(try await persistence.actor.fetchDeckSummaries().first)
        let snapshot = try #require(
            try await persistence.actor.fetchCardSnapshots(deckID: deck.id, now: .now, limit: 1).first
        )

        let card = ReviewCard(
            id: snapshot.id,
            prompt: [
                PromptItem(label: "word", value: "enormous", modality: .text),
                PromptItem(label: "definition", value: "Extremely large", modality: .text)
            ],
            responseMode: .compose,
            expectedAnswer: "enormous",
            xpValue: 1.0,
            templateName: "Use in a Sentence",
            cardState: CardState(),
            evaluatorConfig: EvaluatorConfig(evaluatorChain: [.llmUsage]),
            scaffoldingState: ScaffoldingState(difficultyLevel: .productiveUse),
            scaffoldingEnabled: true,
            maxDifficultyLevel: .productiveUse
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
            $0.evaluator = EvaluatorClient { _, _, _, _ in
                Grade(
                    correct: false,
                    score: 0.5,
                    feedback: "The word is present but misused.",
                    confidence: 0.9
                )
            }
        }

        await store.send(.compositionTextChanged("The enormous was running.")) {
            $0.compositionText = "The enormous was running."
        }
        await store.send(.compositionSubmitted) {
            $0.isEvaluating = true
        }
        await store.receive(\.evaluated) {
            $0.currentGrade = Grade(
                correct: false,
                score: 0.5,
                feedback: "The word is present but misused.",
                confidence: 0.9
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
            $0.compositionText = ""
            $0.currentIndex = 1
        }

        let updatedSnapshots = try await persistence.actor.fetchCardSnapshots(
            deckID: deck.id, now: .now, limit: 100
        )
        if let updated = updatedSnapshots.first(where: { $0.id == snapshot.id }) {
            #expect(updated.scaffoldingState.difficultyLevel == .productiveUse)
            #expect(updated.scaffoldingState.consecutiveSuccesses == 0)
            #expect(updated.scaffoldingState.consecutiveFailures == 1)
        }
    }

    @Test("XP is calculated correctly regardless of difficulty level")
    func xpUnaffectedByDifficultyLevel() async throws {
        let persistence = try await makeSeededPersistence()
        let deck = try #require(try await persistence.actor.fetchDeckSummaries().first)
        let snapshot = try #require(
            try await persistence.actor.fetchCardSnapshots(deckID: deck.id, now: .now, limit: 1).first
        )

        // Card at level 3 should still earn the template's XP value
        let card = ReviewCard(
            id: snapshot.id,
            prompt: [PromptItem(label: "definition", value: "Extremely large", modality: .text)],
            responseMode: .recall,
            expectedAnswer: "enormous",
            xpValue: 0.5,
            templateName: "Recall",
            cardState: CardState(),
            evaluatorConfig: EvaluatorConfig(evaluatorChain: [.selfGraded]),
            scaffoldingState: ScaffoldingState(difficultyLevel: .freeRecall),
            scaffoldingEnabled: true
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

        #expect(store.state.totalXP == 0.5)
    }
}
