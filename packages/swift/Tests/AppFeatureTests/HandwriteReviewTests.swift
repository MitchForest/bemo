import AppFeature
import ComposableArchitecture
import Core
import Foundation
import Persistence
import SwiftData
import Testing

@Suite("Handwrite Review")
@MainActor
struct HandwriteReviewTests {

    // MARK: - Helpers

    private func makeSeededPersistence() async throws -> PersistenceClient {
        let persistence = try PersistenceClient.inMemory()
        try await persistence.actor.seedIfNeeded()
        return persistence
    }

    private func makeHandwriteCard(
        id: PersistentIdentifier,
        expectedAnswer: String = "enormous",
        evaluatorConfig: EvaluatorConfig = EvaluatorConfig(
            evaluatorChain: [.ocrMatch, .fuzzyMatch],
            fuzzyThreshold: 0.8
        ),
        xpValue: Double = 0.5,
        cardState: CardState = CardState()
    ) -> ReviewCard {
        ReviewCard(
            id: id,
            prompt: [PromptItem(label: "definition", value: "Extremely large", modality: .text)],
            responseMode: .handwrite,
            expectedAnswer: expectedAnswer,
            xpValue: xpValue,
            templateName: "Handwrite the Word",
            cardState: cardState,
            evaluatorConfig: evaluatorConfig
        )
    }

    private func makeReviewAssetStore(label: String = UUID().uuidString) throws -> (AssetStore, URL) {
        let documentsDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("handwrite-review-assets", isDirectory: true)
            .appendingPathComponent(label, isDirectory: true)
        try FileManager.default.createDirectory(at: documentsDirectory, withIntermediateDirectories: true)
        return (.live(documentsDirectory: documentsDirectory), documentsDirectory)
    }

    // MARK: - Handwrite submit → OCR → evaluate → grade

    @Test("Handwrite submit: OCR completes → evaluator runs → grade shown")
    func handwriteSubmitOCRSuccess() async throws {
        let persistence = try await makeSeededPersistence()
        let deck = try #require(try await persistence.actor.fetchDeckSummaries().first)
        let snapshot = try #require(
            try await persistence.actor.fetchCardSnapshots(deckID: deck.id, now: .now, limit: 1).first
        )

        let card = makeHandwriteCard(id: snapshot.id, cardState: snapshot.cardState)

        var initialState = ReviewFeature.State(deckID: deck.id, deckName: "Test")
        initialState.cards = [card]
        initialState.isLoading = false
        initialState.canvasHasStrokes = true

        let testClock = TestClock()
        let fakeImageData = Data("fake-image".utf8)

        let store = TestStore(initialState: initialState) {
            ReviewFeature()
        } withDependencies: {
            $0.persistence = persistence
            $0.date = .constant(.now)
            $0.continuousClock = testClock
            $0.ocrClient = OCRClient { _ in
                TextRecognitionResult(text: "enormous", confidence: 0.95)
            }
        }

        // Submit handwriting
        await store.send(.handwriteSubmitted(imageData: fakeImageData)) {
            $0.isEvaluating = true
            $0.canvasDrawingData = fakeImageData
        }

        // OCR completes with recognized text
        await store.receive(\.ocrCompleted) {
            $0.recognizedText = "enormous"
        }

        // Evaluator runs (fuzzyMatch on "enormous" vs "enormous" → correct)
        let expectedGrade = Grade(correct: true, score: 1.0, feedback: "Correct!", confidence: 0.95)
        await store.receive(\.evaluated) {
            $0.currentGrade = expectedGrade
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
            $0.canvasDrawingData = nil
            $0.canvasHasStrokes = false
            $0.recognizedText = nil
            $0.currentIndex = 1
        }
    }

    // MARK: - OCR failure

    @Test("Handwrite submit: OCR fails → error feedback shown")
    func handwriteSubmitOCRFailure() async throws {
        let persistence = try await makeSeededPersistence()
        let deck = try #require(try await persistence.actor.fetchDeckSummaries().first)
        let snapshot = try #require(
            try await persistence.actor.fetchCardSnapshots(deckID: deck.id, now: .now, limit: 1).first
        )

        let card = makeHandwriteCard(id: snapshot.id, cardState: snapshot.cardState)

        var initialState = ReviewFeature.State(deckID: deck.id, deckName: "Test")
        initialState.cards = [card]
        initialState.isLoading = false
        initialState.canvasHasStrokes = true

        let fakeImageData = Data("bad-image".utf8)

        let store = TestStore(initialState: initialState) {
            ReviewFeature()
        } withDependencies: {
            $0.persistence = persistence
            $0.date = .constant(.now)
            $0.ocrClient = OCRClient { _ in
                throw NSError(domain: "OCR", code: 1, userInfo: [
                    NSLocalizedDescriptionKey: "No text recognized"
                ])
            }
        }

        await store.send(.handwriteSubmitted(imageData: fakeImageData)) {
            $0.isEvaluating = true
            $0.canvasDrawingData = fakeImageData
        }

        await store.receive(\.ocrFailed) {
            $0.isEvaluating = false
            $0.canvasDrawingData = nil
            $0.interactionErrorMessage = "Couldn't read your handwriting. Try again or type instead."
        }

        #expect(store.state.currentIndex == 0)
        #expect(store.state.currentGrade == nil)
        #expect(!store.state.showingFeedback)
    }

    // MARK: - Canvas updated

    @Test("Canvas updated: hasStrokes state changes")
    func canvasUpdatedChangesState() async throws {
        let persistence = try await makeSeededPersistence()
        let deck = try #require(try await persistence.actor.fetchDeckSummaries().first)

        var initialState = ReviewFeature.State(deckID: deck.id, deckName: "Test")
        initialState.isLoading = false
        initialState.cards = []
        initialState.interactionErrorMessage =
            "Couldn't read your handwriting. Try writing more clearly and submit again."

        let store = TestStore(initialState: initialState) {
            ReviewFeature()
        } withDependencies: {
            $0.persistence = persistence
        }

        await store.send(.canvasUpdated(hasStrokes: true)) {
            $0.canvasHasStrokes = true
            $0.interactionErrorMessage = nil
        }

        await store.send(.canvasUpdated(hasStrokes: false)) {
            $0.canvasHasStrokes = false
        }
    }

    // MARK: - State reset after feedback

    @Test("After feedback, handwrite state resets")
    func handwriteStateResetsAfterFeedback() async throws {
        let persistence = try await makeSeededPersistence()
        let deck = try #require(try await persistence.actor.fetchDeckSummaries().first)
        let snapshots = try await persistence.actor.fetchCardSnapshots(deckID: deck.id, now: .now, limit: 2)
        guard snapshots.count >= 2 else { return }

        let cards = snapshots.prefix(2).map { snapshot in
            makeHandwriteCard(id: snapshot.id, cardState: snapshot.cardState)
        }

        var initialState = ReviewFeature.State(deckID: deck.id, deckName: "Test")
        initialState.cards = cards
        initialState.isLoading = false
        // Simulate post-evaluation state
        initialState.showingFeedback = true
        initialState.canAdvanceFromFeedback = true
        initialState.currentGrade = Grade(correct: true, score: 1.0, feedback: "Correct!", confidence: 1.0)
        initialState.canvasDrawingData = Data("test".utf8)
        initialState.canvasHasStrokes = true
        initialState.recognizedText = "enormous"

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
            $0.canvasDrawingData = nil
            $0.canvasHasStrokes = false
            $0.recognizedText = nil
            $0.currentIndex = 1
        }
    }

    // MARK: - Vocab handwrite graded via FuzzyMatch

    @Test("Vocab handwrite card graded via FuzzyMatch with mock OCR")
    func vocabHandwriteFuzzyMatch() async throws {
        let persistence = try await makeSeededPersistence()
        let deck = try #require(try await persistence.actor.fetchDeckSummaries().first)
        let snapshot = try #require(
            try await persistence.actor.fetchCardSnapshots(deckID: deck.id, now: .now, limit: 1).first
        )

        let card = makeHandwriteCard(
            id: snapshot.id,
            expectedAnswer: "enormous",
            evaluatorConfig: EvaluatorConfig(
                evaluatorChain: [.ocrMatch, .fuzzyMatch],
                fuzzyThreshold: 0.8
            ),
            cardState: snapshot.cardState
        )

        var initialState = ReviewFeature.State(deckID: deck.id, deckName: "Test")
        initialState.cards = [card]
        initialState.isLoading = false
        initialState.canvasHasStrokes = true

        let testClock = TestClock()

        let store = TestStore(initialState: initialState) {
            ReviewFeature()
        } withDependencies: {
            $0.persistence = persistence
            $0.date = .constant(.now)
            $0.continuousClock = testClock
            // OCR returns a slightly misspelled word
            $0.ocrClient = OCRClient { _ in
                TextRecognitionResult(text: "enormus", confidence: 0.9)
            }
        }

        await store.send(.handwriteSubmitted(imageData: Data("img".utf8))) {
            $0.isEvaluating = true
            $0.canvasDrawingData = Data("img".utf8)
        }

        await store.receive(\.ocrCompleted) {
            $0.recognizedText = "enormus"
        }

        // "enormus" vs "enormous": distance 1, length 8 → similarity 0.875 > 0.8 → correct
        // Confidence: min(evaluator 1.0, OCR 0.9) = 0.9
        await store.receive(\.evaluated) {
            $0.currentGrade = Grade(
                correct: true,
                score: 0.875,
                feedback: "Correct!",
                confidence: 0.9
            )
            $0.showingFeedback = true
            $0.isEvaluating = false
        }

        await store.receive(\.persistCompleted) {
            $0.totalAnswered = 1
            $0.totalXP = 0.5 * 0.875
            $0.correctCount = 1
            $0.canAdvanceFromFeedback = true
        }

        await testClock.advance(by: .seconds(1.2))
        await store.receive(\.feedbackTimerFired) {
            $0.showingFeedback = false
            $0.currentGrade = nil
            $0.canAdvanceFromFeedback = false
            $0.selectedOption = nil
            $0.canvasDrawingData = nil
            $0.canvasHasStrokes = false
            $0.recognizedText = nil
            $0.currentIndex = 1
        }
    }

    // MARK: - Math handwrite graded via NumericMatch

    @Test("Math handwrite card graded via NumericMatch with mock OCR")
    func mathHandwriteNumericMatch() async throws {
        let persistence = try await makeSeededPersistence()
        let deck = try #require(try await persistence.actor.fetchDeckSummaries().first)
        let snapshot = try #require(
            try await persistence.actor.fetchCardSnapshots(deckID: deck.id, now: .now, limit: 1).first
        )

        let card = makeHandwriteCard(
            id: snapshot.id,
            expectedAnswer: "56",
            evaluatorConfig: EvaluatorConfig(evaluatorChain: [.ocrMatch, .numericMatch]),
            cardState: snapshot.cardState
        )

        var initialState = ReviewFeature.State(deckID: deck.id, deckName: "Test")
        initialState.cards = [card]
        initialState.isLoading = false
        initialState.canvasHasStrokes = true

        let testClock = TestClock()

        let store = TestStore(initialState: initialState) {
            ReviewFeature()
        } withDependencies: {
            $0.persistence = persistence
            $0.date = .constant(.now)
            $0.continuousClock = testClock
            $0.ocrClient = OCRClient { _ in
                TextRecognitionResult(text: "56", confidence: 0.99)
            }
        }

        await store.send(.handwriteSubmitted(imageData: Data("img".utf8))) {
            $0.isEvaluating = true
            $0.canvasDrawingData = Data("img".utf8)
        }

        await store.receive(\.ocrCompleted) {
            $0.recognizedText = "56"
        }

        await store.receive(\.evaluated) {
            $0.currentGrade = Grade(correct: true, score: 1.0, feedback: "Correct!", confidence: 0.99)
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
            $0.canvasDrawingData = nil
            $0.canvasHasStrokes = false
            $0.recognizedText = nil
            $0.currentIndex = 1
        }
    }

    // MARK: - Persisted handwriting path

    @Test("Handwrite review persists a resolvable relative handwriting asset path")
    func handwriteReviewPersistsRelativeAssetPath() async throws {
        let persistence = try await makeSeededPersistence()
        let deck = try #require(try await persistence.actor.fetchDeckSummaries().first)
        let snapshot = try #require(
            try await persistence.actor.fetchCardSnapshots(deckID: deck.id, now: .now, limit: 1).first
        )

        let card = makeHandwriteCard(id: snapshot.id, cardState: snapshot.cardState)

        var initialState = ReviewFeature.State(deckID: deck.id, deckName: "Test")
        initialState.cards = [card]
        initialState.isLoading = false
        initialState.canvasHasStrokes = true

        let testClock = TestClock()
        let fakeImageData = Data("fake-image".utf8)
        let (assetStore, documentsDirectory) = try makeReviewAssetStore(label: "persisted-handwriting")

        let store = TestStore(initialState: initialState) {
            ReviewFeature()
        } withDependencies: {
            $0.persistence = persistence
            $0.assetStore = assetStore
            $0.date = .constant(.now)
            $0.continuousClock = testClock
            $0.ocrClient = OCRClient { _ in
                TextRecognitionResult(text: "enormous", confidence: 0.95)
            }
        }

        await store.send(.handwriteSubmitted(imageData: fakeImageData)) {
            $0.isEvaluating = true
            $0.canvasDrawingData = fakeImageData
        }

        await store.receive(\.ocrCompleted) {
            $0.recognizedText = "enormous"
        }

        await store.receive(\.evaluated) {
            $0.currentGrade = Grade(correct: true, score: 1.0, feedback: "Correct!", confidence: 0.95)
            $0.showingFeedback = true
            $0.isEvaluating = false
        }

        await store.receive(\.persistCompleted) {
            $0.totalAnswered = 1
            $0.totalXP = 0.5
            $0.correctCount = 1
            $0.canAdvanceFromFeedback = true
        }

        let responses = try await persistence.actor.fetchDecodedReviewResponses(cardID: card.id)
        let userResponse = try #require(responses.first)

        guard case let .handwriting(imageFilePath) = userResponse else {
            Issue.record("Expected persisted handwriting response")
            return
        }

        #expect(imageFilePath.starts(with: "handwriting/"))
        #expect(imageFilePath.hasSuffix(".png"))
        let persistedURL = documentsDirectory.appendingPathComponent(imageFilePath)
        #expect(FileManager.default.fileExists(atPath: persistedURL.path))

        await testClock.advance(by: .seconds(1.2))
        await store.receive(\.feedbackTimerFired) {
            $0.showingFeedback = false
            $0.currentGrade = nil
            $0.canAdvanceFromFeedback = false
            $0.selectedOption = nil
            $0.canvasDrawingData = nil
            $0.canvasHasStrokes = false
            $0.recognizedText = nil
            $0.interactionErrorMessage = nil
            $0.currentIndex = 1
        }
    }

    @Test("Handwrite storage failure surfaces persistFailed explicitly")
    func handwriteStorageFailureSurfacesPersistFailed() async throws {
        let persistence = try await makeSeededPersistence()
        let deck = try #require(try await persistence.actor.fetchDeckSummaries().first)
        let snapshot = try #require(
            try await persistence.actor.fetchCardSnapshots(deckID: deck.id, now: .now, limit: 1).first
        )

        let card = makeHandwriteCard(id: snapshot.id, cardState: snapshot.cardState)

        var initialState = ReviewFeature.State(deckID: deck.id, deckName: "Test")
        initialState.cards = [card]
        initialState.isLoading = false
        initialState.canvasHasStrokes = true

        let store = TestStore(initialState: initialState) {
            ReviewFeature()
        } withDependencies: {
            $0.persistence = persistence
            $0.date = .constant(.now)
            $0.ocrClient = OCRClient { _ in
                TextRecognitionResult(text: "enormous", confidence: 0.95)
            }
            $0.assetStore = AssetStore(
                copyAsset: { _, _, _ in
                    "/test/imported-assets/deck/file"
                },
                storeReviewData: { _, _ in
                    throw CocoaError(.fileWriteUnknown)
                },
                moveReviewFile: { _, _ in
                    throw CocoaError(.fileWriteUnknown)
                }
            )
        }

        await store.send(.handwriteSubmitted(imageData: Data("img".utf8))) {
            $0.isEvaluating = true
            $0.canvasDrawingData = Data("img".utf8)
        }

        await store.receive(\.ocrCompleted) {
            $0.recognizedText = "enormous"
        }

        await store.receive(\.evaluated) {
            $0.currentGrade = Grade(correct: true, score: 1.0, feedback: "Correct!", confidence: 0.95)
            $0.showingFeedback = true
            $0.isEvaluating = false
        }

        await store.receive(\.persistFailed) {
            $0.showingFeedback = false
            $0.currentGrade = nil
            $0.isEvaluating = false
            $0.canAdvanceFromFeedback = false
            $0.interactionErrorMessage = "Couldn't save your answer. Please try again."
        }
    }

    @Test("Handwrite submit is ignored when the canvas has no strokes")
    func handwriteSubmitIgnoredWithoutStrokes() async throws {
        let persistence = try await makeSeededPersistence()
        let deck = try #require(try await persistence.actor.fetchDeckSummaries().first)
        let snapshot = try #require(
            try await persistence.actor.fetchCardSnapshots(deckID: deck.id, now: .now, limit: 1).first
        )

        let card = makeHandwriteCard(id: snapshot.id, cardState: snapshot.cardState)

        var initialState = ReviewFeature.State(deckID: deck.id, deckName: "Test")
        initialState.cards = [card]
        initialState.isLoading = false
        initialState.canvasHasStrokes = false

        let store = TestStore(initialState: initialState) {
            ReviewFeature()
        } withDependencies: {
            $0.persistence = persistence
        }

        await store.send(.handwriteSubmitted(imageData: Data("img".utf8)))
    }

    @Test("Feedback cannot advance until persistence completes")
    func feedbackCannotAdvanceBeforePersistenceCompletes() async throws {
        let persistence = try await makeSeededPersistence()
        let deck = try #require(try await persistence.actor.fetchDeckSummaries().first)
        let snapshot = try #require(
            try await persistence.actor.fetchCardSnapshots(deckID: deck.id, now: .now, limit: 1).first
        )

        let card = makeHandwriteCard(id: snapshot.id, cardState: snapshot.cardState)

        var initialState = ReviewFeature.State(deckID: deck.id, deckName: "Test")
        initialState.cards = [card]
        initialState.isLoading = false
        initialState.showingFeedback = true
        initialState.currentGrade = Grade(correct: true, score: 1.0, feedback: "Correct!", confidence: 1.0)
        initialState.canAdvanceFromFeedback = false

        let store = TestStore(initialState: initialState) {
            ReviewFeature()
        } withDependencies: {
            $0.persistence = persistence
        }

        await store.send(.nextCard)
    }

    @Test("Manual next card cancels the automatic feedback timer")
    func manualAdvanceCancelsFeedbackTimer() async throws {
        let persistence = try await makeSeededPersistence()
        let deck = try #require(try await persistence.actor.fetchDeckSummaries().first)
        let snapshots = try await persistence.actor.fetchCardSnapshots(deckID: deck.id, now: .now, limit: 2)
        guard snapshots.count >= 2 else { return }

        let cards = snapshots.prefix(2).map { snapshot in
            makeHandwriteCard(id: snapshot.id, cardState: snapshot.cardState)
        }

        var initialState = ReviewFeature.State(deckID: deck.id, deckName: "Test")
        initialState.cards = cards
        initialState.isLoading = false
        initialState.showingFeedback = true
        initialState.currentGrade = Grade(correct: true, score: 1.0, feedback: "Correct!", confidence: 1.0)

        let testClock = TestClock()

        let store = TestStore(initialState: initialState) {
            ReviewFeature()
        } withDependencies: {
            $0.persistence = persistence
            $0.continuousClock = testClock
        }

        await store.send(.persistCompleted(correct: true, xpEarned: 0.5)) {
            $0.totalAnswered = 1
            $0.totalXP = 0.5
            $0.correctCount = 1
            $0.canAdvanceFromFeedback = true
        }

        await store.send(.nextCard) {
            $0.showingFeedback = false
            $0.currentGrade = nil
            $0.canAdvanceFromFeedback = false
            $0.selectedOption = nil
            $0.canvasDrawingData = nil
            $0.canvasHasStrokes = false
            $0.recognizedText = nil
            $0.interactionErrorMessage = nil
            $0.currentIndex = 1
        }

        await testClock.advance(by: .seconds(1.2))
        await store.finish()
    }
}
