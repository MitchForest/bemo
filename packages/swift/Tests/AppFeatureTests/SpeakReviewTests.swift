import AppFeature
import ComposableArchitecture
import Core
import Foundation
import Persistence
import SwiftData
import Testing

@Suite("Speak Review")
@MainActor
struct SpeakReviewTests {

    // MARK: - Helpers

    private func makeSeededPersistence() async throws -> PersistenceClient {
        let persistence = try PersistenceClient.inMemory()
        try await persistence.actor.seedIfNeeded()
        return persistence
    }

    private func makeSpeakCard(
        id: PersistentIdentifier,
        expectedAnswer: String = "enormous",
        evaluatorConfig: EvaluatorConfig = EvaluatorConfig(
            evaluatorChain: [.speechMatch, .fuzzyMatch],
            fuzzyThreshold: 0.7
        ),
        xpValue: Double = 0.5,
        cardState: CardState = CardState()
    ) -> ReviewCard {
        ReviewCard(
            id: id,
            prompt: [PromptItem(label: "definition", value: "Extremely large", modality: .text)],
            responseMode: .speak,
            expectedAnswer: expectedAnswer,
            xpValue: xpValue,
            templateName: "Speak the Word",
            cardState: cardState,
            evaluatorConfig: evaluatorConfig
        )
    }

    private func makeStore(
        deck: DeckSummary,
        cards: [ReviewCard],
        persistence: PersistenceClient,
        testClock: TestClock<Duration> = TestClock(),
        speechResult: SpeechTranscriptionResult = SpeechTranscriptionResult(text: "enormous", confidence: 0.95),
        permissionStatus: SpeechPermissionState = .granted,
        sessionID: UUID = testUUID("00000000-0000-0000-0000-000000000123"),
        recordingURL: URL? = nil,
        finishStream: Bool = true,
        assetStore: AssetStore = .test()
    ) -> TestStore<ReviewFeature.State, ReviewFeature.Action> {
        var initialState = ReviewFeature.State(deckID: deck.id, deckName: "Test")
        initialState.cards = cards
        initialState.isLoading = false

        return TestStore(initialState: initialState) {
            ReviewFeature()
        } withDependencies: {
            $0.persistence = persistence
            $0.assetStore = assetStore
            $0.date = .constant(.now)
            $0.continuousClock = testClock
            $0.speechClient = SpeechClient(
                startListening: {
                    let stream = AsyncStream<SpeechTranscriptionResult> { continuation in
                        continuation.yield(speechResult)
                        if finishStream {
                            continuation.finish()
                        }
                    }
                    return (sessionID, stream)
                },
                stopListening: { _ in
                    (speechResult, recordingURL)
                },
                requestPermission: { true },
                permissionStatus: { permissionStatus }
            )
        }
    }

    private func makeTemporaryAudioFile(label: String = UUID().uuidString) throws -> URL {
        let directoryURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("speak-review-tests", isDirectory: true)
        try FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
        let fileURL = directoryURL.appendingPathComponent("\(label).caf")
        try Data("fake-audio".utf8).write(to: fileURL, options: .atomic)
        return fileURL
    }

    private func makeReviewAssetStore(label: String = UUID().uuidString) throws -> (AssetStore, URL) {
        let documentsDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("speak-review-assets", isDirectory: true)
            .appendingPathComponent(label, isDirectory: true)
        try FileManager.default.createDirectory(at: documentsDirectory, withIntermediateDirectories: true)
        return (.live(documentsDirectory: documentsDirectory), documentsDirectory)
    }

    private static func testUUID(_ value: String) -> UUID {
        UUID(uuidString: value) ?? UUID()
    }

    // MARK: - Speak submit → recognize → evaluate → grade

    @Test("Speak card: record → recognition succeeds → graded correctly → persisted → advances")
    func speakSubmitSuccess() async throws {
        let persistence = try await makeSeededPersistence()
        let deck = try #require(try await persistence.actor.fetchDeckSummaries().first)
        let snapshot = try #require(
            try await persistence.actor.fetchCardSnapshots(deckID: deck.id, now: .now, limit: 1).first
        )

        let card = makeSpeakCard(id: snapshot.id, cardState: snapshot.cardState)
        let testClock = TestClock()
        let sessionID = Self.testUUID("00000000-0000-0000-0000-000000000101")
        let recordingURL = try makeTemporaryAudioFile(label: "speak-success")
        let store = makeStore(
            deck: deck,
            cards: [card],
            persistence: persistence,
            testClock: testClock,
            speechResult: SpeechTranscriptionResult(text: "enormous", confidence: 0.95),
            sessionID: sessionID,
            recordingURL: recordingURL
        )

        // Tap record
        await store.send(.recordTapped)

        await store.receive(.recordingStarted(sessionID)) {
            $0.isRecording = true
            $0.speechSessionID = sessionID
        }

        // Partial transcription arrives
        await store.receive(\.partialTranscription) {
            $0.speechTranscription = "enormous"
        }

        await store.receive(.recordingStreamEnded(sessionID)) {
            $0.isRecording = false
            $0.speechSessionID = nil
        }

        // Recording stops with final result
        await store.receive(.recordingStopped(
            SpeechTranscriptionResult(text: "enormous", confidence: 0.95),
            recordingURL
        )) {
            $0.isRecording = false
            $0.speechSessionID = nil
            $0.speechTranscription = "enormous"
            $0.speechRecordingURL = recordingURL
            $0.isEvaluating = true
        }

        // SpeechMatch evaluator runs: "enormous" vs "enormous" → correct
        let expectedGrade = Grade(correct: true, score: 1.0, feedback: "Great pronunciation!", confidence: 0.95)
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
            $0.isTTSPlaying = false
            $0.isRecording = false
            $0.speechTranscription = nil
            $0.speechPermissionDenied = false
            $0.speechFallbackText = ""
            $0.speechSessionID = nil
            $0.speechRecordingURL = nil
            $0.currentIndex = 1
        }
    }

    // MARK: - Close match

    @Test("Speak card: close match graded with partial score")
    func speakCloseMatch() async throws {
        let persistence = try await makeSeededPersistence()
        let deck = try #require(try await persistence.actor.fetchDeckSummaries().first)
        let snapshot = try #require(
            try await persistence.actor.fetchCardSnapshots(deckID: deck.id, now: .now, limit: 1).first
        )

        let card = makeSpeakCard(id: snapshot.id, cardState: snapshot.cardState)
        let testClock = TestClock()
        let sessionID = Self.testUUID("00000000-0000-0000-0000-000000000102")
        let recordingURL = try makeTemporaryAudioFile(label: "speak-close")
        // "enormus" vs "enormous": distance 1, length 8 → similarity 0.875 > 0.7
        let store = makeStore(
            deck: deck,
            cards: [card],
            persistence: persistence,
            testClock: testClock,
            speechResult: SpeechTranscriptionResult(text: "enormus", confidence: 0.9),
            sessionID: sessionID,
            recordingURL: recordingURL
        )

        await store.send(.recordTapped)

        await store.receive(.recordingStarted(sessionID)) {
            $0.isRecording = true
            $0.speechSessionID = sessionID
        }

        await store.receive(\.partialTranscription) {
            $0.speechTranscription = "enormus"
        }

        await store.receive(.recordingStreamEnded(sessionID)) {
            $0.isRecording = false
            $0.speechSessionID = nil
        }

        await store.receive(.recordingStopped(
            SpeechTranscriptionResult(text: "enormus", confidence: 0.9),
            recordingURL
        )) {
            $0.isRecording = false
            $0.speechSessionID = nil
            $0.speechTranscription = "enormus"
            $0.speechRecordingURL = recordingURL
            $0.isEvaluating = true
        }

        // Score should be 0.875, above 0.7 threshold → correct
        await store.receive(\.evaluated) {
            $0.currentGrade = Grade(
                correct: true,
                score: 0.875,
                feedback: "Great pronunciation!",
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
            $0.isTTSPlaying = false
            $0.isRecording = false
            $0.speechTranscription = nil
            $0.speechPermissionDenied = false
            $0.speechFallbackText = ""
            $0.speechSessionID = nil
            $0.speechRecordingURL = nil
            $0.currentIndex = 1
        }
    }

    // MARK: - Recognition failure (empty result)

    @Test("Speak card: empty recognition result shows error")
    func speakRecognitionEmpty() async throws {
        let persistence = try await makeSeededPersistence()
        let deck = try #require(try await persistence.actor.fetchDeckSummaries().first)
        let snapshot = try #require(
            try await persistence.actor.fetchCardSnapshots(deckID: deck.id, now: .now, limit: 1).first
        )

        let card = makeSpeakCard(id: snapshot.id, cardState: snapshot.cardState)
        let sessionID = Self.testUUID("00000000-0000-0000-0000-000000000103")
        let store = makeStore(
            deck: deck,
            cards: [card],
            persistence: persistence,
            speechResult: SpeechTranscriptionResult(text: "", confidence: 0.0),
            sessionID: sessionID
        )

        await store.send(.recordTapped)

        await store.receive(.recordingStarted(sessionID)) {
            $0.isRecording = true
            $0.speechSessionID = sessionID
        }

        // Empty partial transcription
        await store.receive(\.partialTranscription) {
            $0.speechTranscription = ""
        }

        await store.receive(.recordingStreamEnded(sessionID)) {
            $0.isRecording = false
            $0.speechSessionID = nil
        }

        // Recording stops with empty result
        await store.receive(.recordingStopped(
            SpeechTranscriptionResult(text: "", confidence: 0.0),
            nil
        )) {
            $0.isRecording = false
            $0.speechSessionID = nil
            $0.speechTranscription = ""
            $0.interactionErrorMessage = "Couldn't understand that. Try speaking more clearly."
        }

        // Verify no grade was set
        #expect(store.state.currentGrade == nil)
        #expect(!store.state.showingFeedback)
        #expect(store.state.currentIndex == 0)
    }

    // MARK: - Permission denied

    @Test("Speak card: permission denied falls back to typed submission")
    func speakPermissionDenied() async throws {
        let persistence = try await makeSeededPersistence()
        let deck = try #require(try await persistence.actor.fetchDeckSummaries().first)
        let snapshot = try #require(
            try await persistence.actor.fetchCardSnapshots(deckID: deck.id, now: .now, limit: 1).first
        )

        let card = makeSpeakCard(id: snapshot.id, cardState: snapshot.cardState)
        let testClock = TestClock()
        let store = makeStore(
            deck: deck,
            cards: [card],
            persistence: persistence,
            testClock: testClock,
            permissionStatus: .denied
        )

        await store.send(.recordTapped) {
            $0.speechPermissionDenied = true
        }

        await store.send(.speechFallbackTextChanged("enormous")) {
            $0.speechFallbackText = "enormous"
            $0.interactionErrorMessage = nil
        }

        await store.send(.speechFallbackSubmitted) {
            $0.isEvaluating = true
            $0.canAdvanceFromFeedback = false
            $0.interactionErrorMessage = nil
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
            $0.canvasDrawingData = nil
            $0.canvasHasStrokes = false
            $0.recognizedText = nil
            $0.isTTSPlaying = false
            $0.isRecording = false
            $0.speechTranscription = nil
            $0.speechPermissionDenied = false
            $0.speechFallbackText = ""
            $0.speechSessionID = nil
            $0.speechRecordingURL = nil
            $0.currentIndex = 1
        }
    }

    // MARK: - Speech recognition throws

    @Test("Speak card: speech recognition failure shows error message")
    func speakRecognitionFails() async throws {
        let persistence = try await makeSeededPersistence()
        let deck = try #require(try await persistence.actor.fetchDeckSummaries().first)
        let snapshot = try #require(
            try await persistence.actor.fetchCardSnapshots(deckID: deck.id, now: .now, limit: 1).first
        )

        let card = makeSpeakCard(id: snapshot.id, cardState: snapshot.cardState)

        var initialState = ReviewFeature.State(deckID: deck.id, deckName: "Test")
        initialState.cards = [card]
        initialState.isLoading = false

        let store = TestStore(initialState: initialState) {
            ReviewFeature()
        } withDependencies: {
            $0.persistence = persistence
            $0.date = .constant(.now)
            $0.speechClient = SpeechClient(
                startListening: {
                    throw AIProviderError.speechRecognitionFailed("Not available")
                },
                stopListening: { _ in
                    (SpeechTranscriptionResult(text: "", confidence: 0.0), nil)
                },
                requestPermission: { true },
                permissionStatus: { .granted }
            )
        }

        await store.send(.recordTapped)

        await store.receive(\.speechRecognitionFailed) {
            $0.isRecording = false
            $0.interactionErrorMessage = "Couldn't understand that. Try speaking more clearly."
        }
    }

    // MARK: - Permission request flow

    @Test("Speak card: permission not determined → request → granted → recording starts")
    func speakPermissionRequestGranted() async throws {
        let persistence = try await makeSeededPersistence()
        let deck = try #require(try await persistence.actor.fetchDeckSummaries().first)
        let snapshot = try #require(
            try await persistence.actor.fetchCardSnapshots(deckID: deck.id, now: .now, limit: 1).first
        )

        let card = makeSpeakCard(id: snapshot.id, cardState: snapshot.cardState)
        let testClock = TestClock()
        let speechResult = SpeechTranscriptionResult(text: "enormous", confidence: 0.95)
        let sessionID = Self.testUUID("00000000-0000-0000-0000-000000000104")
        let recordingURL = try makeTemporaryAudioFile(label: "speak-permission")

        var initialState = ReviewFeature.State(deckID: deck.id, deckName: "Test")
        initialState.cards = [card]
        initialState.isLoading = false

        let store = TestStore(initialState: initialState) {
            ReviewFeature()
        } withDependencies: {
            $0.persistence = persistence
            $0.date = .constant(.now)
            $0.continuousClock = testClock
            $0.speechClient = SpeechClient(
                startListening: {
                    let stream = AsyncStream<SpeechTranscriptionResult> { continuation in
                        continuation.yield(speechResult)
                        continuation.finish()
                    }
                    return (sessionID, stream)
                },
                stopListening: { _ in
                    (speechResult, recordingURL)
                },
                requestPermission: { true },
                permissionStatus: { .notDetermined }
            )
        }

        // Tap record → permission not determined → request fires
        await store.send(.recordTapped)

        // Permission granted
        await store.receive(.permissionResult(true))

        await store.receive(.recordingStarted(sessionID)) {
            $0.isRecording = true
            $0.speechSessionID = sessionID
        }

        // Partial transcription
        await store.receive(\.partialTranscription) {
            $0.speechTranscription = "enormous"
        }

        await store.receive(.recordingStreamEnded(sessionID)) {
            $0.isRecording = false
            $0.speechSessionID = nil
        }

        // Recording stops
        await store.receive(.recordingStopped(speechResult, recordingURL)) {
            $0.isRecording = false
            $0.speechSessionID = nil
            $0.speechTranscription = "enormous"
            $0.speechRecordingURL = recordingURL
            $0.isEvaluating = true
        }

        // Evaluated
        await store.receive(\.evaluated) {
            $0.currentGrade = Grade(correct: true, score: 1.0, feedback: "Great pronunciation!", confidence: 0.95)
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
            $0.isTTSPlaying = false
            $0.isRecording = false
            $0.speechTranscription = nil
            $0.speechPermissionDenied = false
            $0.speechFallbackText = ""
            $0.speechSessionID = nil
            $0.speechRecordingURL = nil
            $0.currentIndex = 1
        }
    }

    @Test("Speak card: manual stop finalizes the current session")
    func speakManualStop() async throws {
        let persistence = try await makeSeededPersistence()
        let deck = try #require(try await persistence.actor.fetchDeckSummaries().first)
        let snapshot = try #require(
            try await persistence.actor.fetchCardSnapshots(deckID: deck.id, now: .now, limit: 1).first
        )

        let card = makeSpeakCard(id: snapshot.id, cardState: snapshot.cardState)
        let testClock = TestClock()
        let sessionID = Self.testUUID("00000000-0000-0000-0000-000000000105")
        let recordingURL = try makeTemporaryAudioFile(label: "speak-manual-stop")
        let store = makeStore(
            deck: deck,
            cards: [card],
            persistence: persistence,
            testClock: testClock,
            speechResult: SpeechTranscriptionResult(text: "enormous", confidence: 0.95),
            sessionID: sessionID,
            recordingURL: recordingURL,
            finishStream: false
        )

        await store.send(.recordTapped)

        await store.receive(.recordingStarted(sessionID)) {
            $0.isRecording = true
            $0.speechSessionID = sessionID
        }

        await store.receive(\.partialTranscription) {
            $0.speechTranscription = "enormous"
        }

        await store.send(.recordTapped) {
            $0.isRecording = false
            $0.speechSessionID = nil
        }

        await store.receive(.recordingStopped(
            SpeechTranscriptionResult(text: "enormous", confidence: 0.95),
            recordingURL
        )) {
            $0.isRecording = false
            $0.speechSessionID = nil
            $0.speechTranscription = "enormous"
            $0.speechRecordingURL = recordingURL
            $0.isEvaluating = true
        }

        await store.receive(\.evaluated) {
            $0.currentGrade = Grade(correct: true, score: 1.0, feedback: "Great pronunciation!", confidence: 0.95)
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
            $0.isTTSPlaying = false
            $0.isRecording = false
            $0.speechTranscription = nil
            $0.speechPermissionDenied = false
            $0.speechFallbackText = ""
            $0.speechSessionID = nil
            $0.speechRecordingURL = nil
            $0.currentIndex = 1
        }
    }

    @Test("Speak review persists a resolvable relative speech asset path")
    func speakReviewPersistsRelativeAssetPath() async throws {
        let persistence = try await makeSeededPersistence()
        let deck = try #require(try await persistence.actor.fetchDeckSummaries().first)
        let snapshot = try #require(
            try await persistence.actor.fetchCardSnapshots(deckID: deck.id, now: .now, limit: 1).first
        )

        let card = makeSpeakCard(id: snapshot.id, cardState: snapshot.cardState)
        let testClock = TestClock()
        let sessionID = Self.testUUID("00000000-0000-0000-0000-000000000106")
        let recordingURL = try makeTemporaryAudioFile(label: "speak-persisted-path")
        let (assetStore, documentsDirectory) = try makeReviewAssetStore(label: "persisted-speech")
        let store = makeStore(
            deck: deck,
            cards: [card],
            persistence: persistence,
            testClock: testClock,
            sessionID: sessionID,
            recordingURL: recordingURL,
            assetStore: assetStore
        )

        await store.send(.recordTapped)
        await store.receive(.recordingStarted(sessionID)) {
            $0.isRecording = true
            $0.speechSessionID = sessionID
        }
        await store.receive(\.partialTranscription) {
            $0.speechTranscription = "enormous"
        }
        await store.receive(.recordingStreamEnded(sessionID)) {
            $0.isRecording = false
            $0.speechSessionID = nil
        }
        await store.receive(.recordingStopped(
            SpeechTranscriptionResult(text: "enormous", confidence: 0.95),
            recordingURL
        )) {
            $0.isEvaluating = true
            $0.speechTranscription = "enormous"
            $0.speechRecordingURL = recordingURL
        }
        await store.receive(\.evaluated) {
            $0.currentGrade = Grade(correct: true, score: 1.0, feedback: "Great pronunciation!", confidence: 0.95)
            $0.showingFeedback = true
            $0.isEvaluating = false
        }
        await store.receive(\.persistCompleted) {
            $0.totalAnswered = 1
            $0.totalXP = 0.5
            $0.correctCount = 1
            $0.canAdvanceFromFeedback = true
        }

        let responses = try await persistence.actor.fetchDecodedReviewResponses(cardID: snapshot.id)
        let userResponse = try #require(responses.last)
        guard case let .speech(audioFilePath) = userResponse else {
            Issue.record("Expected persisted speech response")
            return
        }

        #expect(audioFilePath.hasPrefix("speech/"))
        #expect(!audioFilePath.isEmpty)

        let persistedURL = documentsDirectory.appendingPathComponent(audioFilePath)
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
            $0.isTTSPlaying = false
            $0.isRecording = false
            $0.speechTranscription = nil
            $0.speechPermissionDenied = false
            $0.speechFallbackText = ""
            $0.speechSessionID = nil
            $0.speechRecordingURL = nil
            $0.currentIndex = 1
        }
    }
}
