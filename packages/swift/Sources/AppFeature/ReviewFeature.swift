import ComposableArchitecture
import Core
import Foundation
import Models
import Persistence
import Scheduler
import SwiftData

@Reducer
public struct ReviewFeature {
    @ObservableState
    public struct State: Equatable, Sendable {
        public var deckID: PersistentIdentifier
        public var deckName: String
        public var cards: [ReviewCard] = []
        public var currentIndex: Int = 0
        public var isLoading = true
        public var loadError: String?

        // Current card interaction
        public var selectedOption: String?
        public var currentGrade: Grade?
        public var showingFeedback = false
        public var isEvaluating = false
        public var canAdvanceFromFeedback = false
        public var requiresManualSelfGrade = false
        public var pendingManualUserResponse: UserResponse?

        // Handwrite mode
        public var canvasDrawingData: Data?
        public var canvasHasStrokes: Bool = false
        public var recognizedText: String?
        public var interactionErrorMessage: String?

        // TTS
        public var isTTSPlaying: Bool = false

        // Speak mode
        public var isRecording: Bool = false
        public var speechTranscription: String?
        public var speechPermissionDenied: Bool = false
        public var speechFallbackText: String = ""
        public var speechSessionID: UUID?
        public var speechRecordingURL: URL?

        // Compose mode
        public var compositionText: String = ""

        // Preferences
        public var preferences = UserPreferences()
        public var autoplayAudio: Bool = false

        // Next due date (shown when no cards are due)
        public var nextDueDate: Date?

        // Session totals
        public var totalXP: Double = 0.0
        public var correctCount: Int = 0
        public var totalAnswered: Int = 0

        // Derived
        public var currentCard: ReviewCard? {
            guard currentIndex < cards.count else { return nil }
            return cards[currentIndex]
        }

        public var isSessionComplete: Bool {
            !cards.isEmpty && currentIndex >= cards.count
        }

        public init(deckID: PersistentIdentifier, deckName: String) {
            self.deckID = deckID
            self.deckName = deckName
        }
    }

    public enum Action: Sendable, Equatable {
        // Lifecycle
        case onAppear
        case sessionLoaded([ReviewCard])
        case sessionLoadFailed(String)

        // Recall mode
        case recallTapped(correct: Bool)

        // Select mode
        case optionSelected(String)
        case submitTapped

        // Handwrite mode
        case canvasUpdated(hasStrokes: Bool)
        case handwriteSubmitted(imageData: Data)
        case ocrCompleted(String, Double)
        case ocrFailed

        // TTS
        case ttsPlayTapped(text: String)
        case ttsStopTapped
        case ttsFinished

        // Speak mode
        case recordTapped
        case permissionResult(Bool)
        case recordingStarted(UUID)
        case partialTranscription(String)
        case recordingStreamEnded(UUID)
        case recordingStopped(SpeechTranscriptionResult, URL?)
        case speechRecognitionFailed
        case speechFallbackTextChanged(String)
        case speechFallbackSubmitted

        // Compose mode
        case compositionTextChanged(String)
        case compositionSubmitted
        case selfGradeSubmitted(Bool)

        // Preferences
        case preferencesLoaded(UserPreferences)

        // Error fallbacks
        case typeInsteadTapped
        case nextDueDateLoaded(Date?)

        // Evaluation flow
        case evaluated(Grade, UserResponse, Rating, Double)
        case persistCompleted(correct: Bool, xpEarned: Double)
        case persistFailed
        case nextCard
        case feedbackTimerFired

        // Navigation
        case dismissTapped
    }

    @Dependency(\.reviewSession) var reviewSession
    @Dependency(\.evaluator) var evaluator
    @Dependency(\.scheduler) var scheduler
    @Dependency(\.persistence) var persistence
    @Dependency(\.ocrClient) var ocrClient
    @Dependency(\.ttsClient) var ttsClient
    @Dependency(\.speechClient) var speechClient
    @Dependency(\.feedbackClient) var feedbackClient
    @Dependency(\.assetStore) var assetStore
    @Dependency(\.date) var date
    @Dependency(\.continuousClock) var clock

    private enum CancelID {
        case feedbackTimer
        case ttsPlayback
        case speechListening
    }

    public init() {}

    public var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case .onAppear:
                let deckID = state.deckID
                let now = date.now
                let session = reviewSession
                let actor = persistence.actor
                return .run { send in
                    do {
                        let prefs = try await actor.fetchPreferences()
                        await send(.preferencesLoaded(prefs))
                        let cards = try await session.buildSession(deckID, now, prefs)
                        await send(.sessionLoaded(cards))
                    } catch {
                        let message = if let sessionError = error as? ReviewSessionError {
                            sessionError.errorDescription ?? error.localizedDescription
                        } else {
                            error.localizedDescription
                        }
                        await send(.sessionLoadFailed(message))
                    }
                }

            case let .sessionLoaded(cards):
                state.cards = cards
                state.isLoading = false
                state.loadError = nil
                state.interactionErrorMessage = nil
                state.canAdvanceFromFeedback = false
                if cards.isEmpty {
                    let deckID = state.deckID
                    let actor = persistence.actor
                    return .run { send in
                        let nextDue = await actor.fetchNextDueDate(deckID: deckID)
                        await send(.nextDueDateLoaded(nextDue))
                    }
                }
                return autoplayEffect(for: state)

            case let .sessionLoadFailed(message):
                state.isLoading = false
                state.loadError = message
                return .none

            // MARK: - Recall mode

            case let .recallTapped(correct):
                guard let card = state.currentCard else { return .none }
                state.isEvaluating = true
                state.interactionErrorMessage = nil
                state.canAdvanceFromFeedback = false

                let grade = Grade(
                    correct: correct,
                    score: correct ? 1.0 : 0.0,
                    feedback: correct ? "Correct!" : "The answer is '\(card.expectedAnswer)'.",
                    confidence: 1.0
                )
                let userResponse = UserResponse.recall(correct: correct)
                let rating: Rating = correct ? .good : .again
                let xpEarned = correct ? card.xpValue * grade.score : 0.0

                return .merge(
                    playButtonPressEffect(for: state),
                    .send(.evaluated(grade, userResponse, rating, xpEarned))
                )

            // MARK: - Select mode

            case let .optionSelected(option):
                state.selectedOption = option
                state.interactionErrorMessage = nil
                return .none

            case .submitTapped:
                guard let card = state.currentCard,
                      let selected = state.selectedOption else { return .none }
                state.isEvaluating = true
                state.interactionErrorMessage = nil
                state.canAdvanceFromFeedback = false

                let expected = card.expectedAnswer
                let eval = evaluator
                let userResponse = UserResponse.selection(selected)

                return .merge(
                    playButtonPressEffect(for: state),
                    .run { send in
                        let grade = try await eval.evaluate(
                            expected,
                            selected,
                            EvaluationContext(targetTerm: expected),
                            card.evaluatorConfig
                        )
                        let rating: Rating = grade.correct ? .good : .again
                        let xpEarned = grade.correct ? card.xpValue * grade.score : 0.0
                        await send(.evaluated(grade, userResponse, rating, xpEarned))
                    }
                )

            // MARK: - Handwrite mode

            case let .canvasUpdated(hasStrokes):
                state.canvasHasStrokes = hasStrokes
                state.recognizedText = nil
                if hasStrokes {
                    state.interactionErrorMessage = nil
                }
                return .none

            case let .handwriteSubmitted(imageData):
                guard state.currentCard != nil, state.canvasHasStrokes else { return .none }
                state.isEvaluating = true
                state.canvasDrawingData = imageData
                state.recognizedText = nil
                state.interactionErrorMessage = nil
                state.canAdvanceFromFeedback = false
                let ocr = ocrClient
                return .merge(
                    playButtonPressEffect(for: state),
                    .run { send in
                        do {
                            let result = try await ocr.recognizeHandwriting(imageData)
                            await send(.ocrCompleted(result.text, result.confidence))
                        } catch {
                            await send(.ocrFailed)
                        }
                    }
                )

            case let .ocrCompleted(recognizedText, confidence):
                guard let card = state.currentCard else { return .none }
                state.recognizedText = recognizedText
                state.interactionErrorMessage = nil
                let expected = card.expectedAnswer
                let eval = evaluator
                let config = card.evaluatorConfig
                let xpValue = card.xpValue
                return .run { send in
                    let grade = try await eval.evaluate(
                        expected,
                        recognizedText,
                        EvaluationContext(targetTerm: expected),
                        config
                    )
                    let adjustedGrade = Grade(
                        correct: grade.correct,
                        score: grade.score,
                        feedback: grade.feedback,
                        confidence: min(grade.confidence, confidence)
                    )
                    let rating: Rating = adjustedGrade.correct ? .good : .again
                    let xpEarned = adjustedGrade.correct ? xpValue * adjustedGrade.score : 0.0
                    let userResponse = UserResponse.handwriting(imageFilePath: "")
                    await send(.evaluated(adjustedGrade, userResponse, rating, xpEarned))
                }

            case .ocrFailed:
                state.isEvaluating = false
                state.recognizedText = nil
                state.canvasDrawingData = nil
                state.canAdvanceFromFeedback = false
                state.interactionErrorMessage =
                    "Couldn't read your handwriting. Try again or type instead."
                return .none

            // MARK: - Error fallbacks

            case .typeInsteadTapped:
                guard state.currentIndex < state.cards.count else { return .none }
                state.cards[state.currentIndex].responseMode = .type
                state.cards[state.currentIndex].evaluatorConfig = fallbackEvaluatorConfig(
                    from: state.cards[state.currentIndex].evaluatorConfig
                )
                state.canvasDrawingData = nil
                state.canvasHasStrokes = false
                state.recognizedText = nil
                state.interactionErrorMessage = nil
                state.compositionText = ""
                return .none

            case let .preferencesLoaded(preferences):
                state.preferences = preferences
                state.autoplayAudio = preferences.autoplayAudio
                return autoplayEffect(for: state)

            case let .nextDueDateLoaded(date):
                state.nextDueDate = date
                return .none

            // MARK: - TTS

            case let .ttsPlayTapped(text):
                state.isTTSPlaying = true
                let tts = ttsClient
                return .run { send in
                    await tts.speak(text, "en-US", 0.5)
                    await send(.ttsFinished)
                }
                .cancellable(id: CancelID.ttsPlayback, cancelInFlight: true)

            case .ttsStopTapped:
                state.isTTSPlaying = false
                let tts = ttsClient
                return .merge(
                    .cancel(id: CancelID.ttsPlayback),
                    .run { _ in await tts.stop() }
                )

            case .ttsFinished:
                state.isTTSPlaying = false
                return .none

            // MARK: - Speak mode

            case .recordTapped:
                guard state.currentCard != nil else { return .none }
                state.interactionErrorMessage = nil
                state.speechRecordingURL = nil

                if state.isRecording, let sessionID = state.speechSessionID {
                    state.isRecording = false
                    state.speechSessionID = nil
                    return .merge(
                        stopTTSEffect(isPlaying: state.isTTSPlaying),
                        .cancel(id: CancelID.speechListening),
                        .run { [speech = speechClient] send in
                            let capture = await speech.stopListening(sessionID)
                            await send(.recordingStopped(capture.result, capture.recordingURL))
                        }
                    )
                }

                let stopTTS = stopTTSEffect(isPlaying: state.isTTSPlaying)
                state.isTTSPlaying = false

                let status = speechClient.permissionStatus()
                switch status {
                case .granted:
                    state.speechPermissionDenied = false
                    return .merge(stopTTS, startRecording())
                case .notDetermined:
                    let speech = speechClient
                    return .merge(stopTTS, .run { send in
                        let granted = await speech.requestPermission()
                        await send(.permissionResult(granted))
                    })
                case .denied, .restricted:
                    state.speechPermissionDenied = true
                    state.isRecording = false
                    return stopTTS
                }

            case let .permissionResult(granted):
                if granted {
                    state.speechPermissionDenied = false
                    return startRecording()
                } else {
                    state.isRecording = false
                    state.speechPermissionDenied = true
                    return .none
                }

            case let .recordingStarted(sessionID):
                state.isRecording = true
                state.speechSessionID = sessionID
                return .none

            case let .partialTranscription(text):
                state.speechTranscription = text
                return .none

            case let .recordingStreamEnded(sessionID):
                guard state.speechSessionID == sessionID else { return .none }
                state.isRecording = false
                state.speechSessionID = nil
                let speech = speechClient
                return .run { send in
                    let capture = await speech.stopListening(sessionID)
                    await send(.recordingStopped(capture.result, capture.recordingURL))
                }

            case let .recordingStopped(result, recordingURL):
                state.isRecording = false
                state.speechSessionID = nil
                state.speechTranscription = result.text
                state.speechRecordingURL = recordingURL
                guard let card = state.currentCard, !result.text.isEmpty else {
                    state.speechRecordingURL = nil
                    state.interactionErrorMessage = "Couldn't understand that. Try speaking more clearly."
                    return .none
                }
                state.isEvaluating = true
                state.canAdvanceFromFeedback = false
                let expected = card.expectedAnswer
                let eval = evaluator
                let config = card.evaluatorConfig
                let xpValue = card.xpValue
                let confidence = result.confidence
                return .run { send in
                    let grade = try await eval.evaluate(
                        expected,
                        result.text,
                        EvaluationContext(targetTerm: expected),
                        config
                    )
                    let adjustedGrade = Grade(
                        correct: grade.correct,
                        score: grade.score,
                        feedback: grade.feedback,
                        confidence: min(grade.confidence, confidence)
                    )
                    let rating: Rating = adjustedGrade.correct ? .good : .again
                    let xpEarned = adjustedGrade.correct ? xpValue * adjustedGrade.score : 0.0
                    let userResponse = UserResponse.speech(audioFilePath: "")
                    await send(.evaluated(adjustedGrade, userResponse, rating, xpEarned))
                }

            case .speechRecognitionFailed:
                state.isRecording = false
                state.speechSessionID = nil
                state.speechRecordingURL = nil
                state.isEvaluating = false
                state.interactionErrorMessage = "Couldn't understand that. Try speaking more clearly."
                return .cancel(id: CancelID.speechListening)

            case let .speechFallbackTextChanged(text):
                state.speechFallbackText = text
                if !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    state.interactionErrorMessage = nil
                }
                return .none

            case .speechFallbackSubmitted:
                guard let card = state.currentCard else { return .none }
                let responseText = state.speechFallbackText.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !responseText.isEmpty else {
                    state.interactionErrorMessage = "Type the answer to continue."
                    return .none
                }

                state.isEvaluating = true
                state.canAdvanceFromFeedback = false
                state.interactionErrorMessage = nil
                let eval = evaluator
                let config = fallbackEvaluatorConfig(from: card.evaluatorConfig)
                let expected = card.expectedAnswer
                let userResponse = UserResponse.text(responseText)

                return .merge(
                    playButtonPressEffect(for: state),
                    .run { send in
                        let grade = try await eval.evaluate(
                            expected,
                            responseText,
                            EvaluationContext(targetTerm: expected),
                            config
                        )
                        let rating: Rating = grade.correct ? .good : .again
                        let xpEarned = grade.correct ? card.xpValue * grade.score : 0.0
                        await send(.evaluated(grade, userResponse, rating, xpEarned))
                    }
                )

            // MARK: - Compose mode

            case let .compositionTextChanged(text):
                state.compositionText = text
                if !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    state.interactionErrorMessage = nil
                }
                return .none

            case .compositionSubmitted:
                guard let card = state.currentCard else { return .none }
                let responseText = state.compositionText.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !responseText.isEmpty else {
                    state.interactionErrorMessage = "Write a response to continue."
                    return .none
                }

                state.isEvaluating = true
                state.canAdvanceFromFeedback = false
                state.interactionErrorMessage = nil
                let eval = evaluator
                let config = card.evaluatorConfig
                let expected = card.expectedAnswer

                // Type mode uses text response; compose mode uses composition response
                let isTypeMode = card.responseMode == .type
                let userResponse = isTypeMode
                    ? UserResponse.text(responseText)
                    : UserResponse.compositionText(responseText)

                // Build evaluation context with definition from prompt items
                var metadata: [String: String] = [:]
                if let definition = card.prompt.first(where: { $0.label == "definition" })?.value {
                    metadata["definition"] = definition
                }
                let context = EvaluationContext(targetTerm: expected, metadata: metadata)

                return .merge(
                    playButtonPressEffect(for: state),
                    .run { send in
                        let grade = try await eval.evaluate(expected, responseText, context, config)
                        // Type mode: binary correct/incorrect. Compose mode: score-based rating.
                        let rating: Rating = isTypeMode
                            ? (grade.correct ? .good : .again)
                            : Rating.from(score: grade.score)
                        let xpEarned = grade.correct ? card.xpValue * grade.score : 0.0
                        await send(.evaluated(grade, userResponse, rating, xpEarned))
                    }
                )

            case let .selfGradeSubmitted(correct):
                guard let card = state.currentCard,
                      let userResponse = state.pendingManualUserResponse
                else {
                    return .none
                }

                state.requiresManualSelfGrade = false
                let grade = Grade(
                    correct: correct,
                    score: correct ? 1.0 : 0.0,
                    feedback: correct ? "Correct!" : "The answer is '\(card.expectedAnswer)'.",
                    confidence: 1.0
                )
                let rating: Rating = correct ? .good : .again
                let xpEarned = correct ? card.xpValue : 0.0
                return .merge(
                    playButtonPressEffect(for: state),
                    .send(.evaluated(grade, userResponse, rating, xpEarned))
                )

            // MARK: - Evaluation flow

            case let .evaluated(grade, userResponse, rating, xpEarned):
                guard let card = state.currentCard else { return .none }
                if grade.confidence == 0.0 {
                    state.currentGrade = grade
                    state.showingFeedback = true
                    state.isEvaluating = false
                    state.canAdvanceFromFeedback = false
                    state.requiresManualSelfGrade = true
                    state.pendingManualUserResponse = userResponse
                    return .none
                }

                state.currentGrade = grade
                state.showingFeedback = true
                state.isEvaluating = false
                state.canAdvanceFromFeedback = false
                state.requiresManualSelfGrade = false
                state.pendingManualUserResponse = nil

                // Schedule next review with scaffolding support and persist
                let now = date.now
                let sched = scheduler
                let cardID = card.id
                let actor = persistence.actor
                let canvasImageData = state.canvasDrawingData
                let speechRecordingURL = state.speechRecordingURL
                let assets = assetStore

                // Use scaffolded scheduling when enabled, plain FSRS otherwise
                let fsrsOutput: SchedulingOutput
                let updatedScaffolding: ScaffoldingState?
                if card.scaffoldingEnabled {
                    let scaffolded = sched.scheduleWithScaffolding(
                        cardState: card.cardState,
                        rating: rating,
                        wasCorrect: grade.correct,
                        scaffolding: card.scaffoldingState,
                        maxDifficultyLevel: card.maxDifficultyLevel,
                        now: now
                    )
                    fsrsOutput = scaffolded.schedulingOutput
                    updatedScaffolding = scaffolded.scaffoldingState
                } else {
                    fsrsOutput = sched.schedule(cardState: card.cardState, rating: rating, now: now)
                    updatedScaffolding = nil
                }

                return .run { send in
                    do {
                        let finalResponse = try await persistResponse(
                            userResponse,
                            canvasImageData: canvasImageData,
                            speechRecordingURL: speechRecordingURL,
                            assetStore: assets
                        )

                        let review = try ReviewModel(
                            userResponse: finalResponse,
                            grade: grade,
                            rating: rating,
                            xpEarned: xpEarned
                        )
                        try await actor.recordReview(
                            cardID: cardID,
                            review: review,
                            newState: fsrsOutput.cardState,
                            newScaffoldingState: updatedScaffolding
                        )
                        await send(.persistCompleted(correct: grade.correct, xpEarned: xpEarned))
                    } catch {
                        await send(.persistFailed)
                    }
                }

            case let .persistCompleted(correct, xpEarned):
                state.totalAnswered += 1
                state.totalXP += xpEarned
                if correct { state.correctCount += 1 }
                state.canAdvanceFromFeedback = true
                let clk = clock
                let feedback = feedbackClient
                let shouldPlayFeedback = state.preferences.hapticsEnabled
                    || state.preferences.soundEffectsEnabled
                return .run { send in
                    if shouldPlayFeedback && correct {
                        await feedback.playCorrect()
                    } else if shouldPlayFeedback {
                        await feedback.playIncorrect()
                    }
                    try await clk.sleep(for: .seconds(1.2))
                    await send(.feedbackTimerFired)
                }
                .cancellable(id: CancelID.feedbackTimer, cancelInFlight: true)

            case .persistFailed:
                state.showingFeedback = false
                state.currentGrade = nil
                state.isEvaluating = false
                state.canAdvanceFromFeedback = false
                state.interactionErrorMessage = "Couldn't save your answer. Please try again."
                return .none

            case .feedbackTimerFired:
                guard state.canAdvanceFromFeedback else { return .none }
                state.resetCurrentInteraction(advanceToNextCard: true)
                return autoplayEffect(for: state)

            case .nextCard:
                guard state.canAdvanceFromFeedback else { return .none }
                let stopRecording = stopRecordingEffect(for: state.speechSessionID)
                let stopTTS = stopTTSEffect(isPlaying: state.isTTSPlaying)
                state.resetCurrentInteraction(advanceToNextCard: true)
                return .merge(
                    stopRecording,
                    stopTTS,
                    .cancel(id: CancelID.feedbackTimer),
                    .cancel(id: CancelID.speechListening),
                    autoplayEffect(for: state)
                )

            case .dismissTapped:
                let stopRecording = stopRecordingEffect(for: state.speechSessionID)
                return .merge(
                    stopRecording,
                    stopTTSEffect(isPlaying: state.isTTSPlaying),
                    .cancel(id: CancelID.speechListening),
                    .cancel(id: CancelID.feedbackTimer)
                )
            }
        }
    }

    private func startRecording() -> Effect<Action> {
        let speech = speechClient
        return .run { send in
            do {
                let listening = try await speech.startListening()
                await send(.recordingStarted(listening.id))
                for await partial in listening.stream {
                    await send(.partialTranscription(partial.text))
                }
                await send(.recordingStreamEnded(listening.id))
            } catch {
                await send(.speechRecognitionFailed)
            }
        }
        .cancellable(id: CancelID.speechListening, cancelInFlight: true)
    }

    private func stopTTSEffect(isPlaying: Bool) -> Effect<Action> {
        guard isPlaying else {
            return .cancel(id: CancelID.ttsPlayback)
        }

        let tts = ttsClient
        return .merge(
            .cancel(id: CancelID.ttsPlayback),
            .run { _ in await tts.stop() }
        )
    }

    private func playButtonPressEffect(for state: State) -> Effect<Action> {
        guard state.preferences.hapticsEnabled else {
            return .none
        }
        let feedback = feedbackClient
        return .run { _ in
            await feedback.playButtonPress()
        }
    }

    /// If autoplay is enabled and the current card has an audio prompt, fire TTS.
    private func autoplayEffect(for state: State) -> Effect<Action> {
        guard state.autoplayAudio,
              let card = state.currentCard,
              let audioItem = card.prompt.first(where: { $0.modality == .audio })
        else {
            return .none
        }
        return .send(.ttsPlayTapped(text: audioItem.value))
    }

    private func stopRecordingEffect(for sessionID: UUID?) -> Effect<Action> {
        guard let sessionID else {
            return .none
        }

        let speech = speechClient
        return .run { _ in
            _ = await speech.stopListening(sessionID)
        }
    }
}

private extension ReviewFeature.State {
    mutating func resetCurrentInteraction(advanceToNextCard: Bool) {
        showingFeedback = false
        currentGrade = nil
        isEvaluating = false
        canAdvanceFromFeedback = false
        requiresManualSelfGrade = false
        pendingManualUserResponse = nil
        selectedOption = nil
        canvasDrawingData = nil
        canvasHasStrokes = false
        recognizedText = nil
        interactionErrorMessage = nil
        isTTSPlaying = false
        isRecording = false
        speechTranscription = nil
        speechPermissionDenied = false
        speechFallbackText = ""
        speechSessionID = nil
        speechRecordingURL = nil
        compositionText = ""
        if advanceToNextCard {
            currentIndex += 1
        }
    }
}

private func persistResponse(
    _ userResponse: UserResponse,
    canvasImageData: Data?,
    speechRecordingURL: URL?,
    assetStore: AssetStore
) async throws -> UserResponse {
    guard case .handwriting = userResponse,
          let imageData = canvasImageData
    else {
        return try await persistSpeechResponse(
            userResponse,
            speechRecordingURL: speechRecordingURL,
            assetStore: assetStore
        )
    }

    let relativePath = try await assetStore.storeReviewData(imageData, .handwritingPNG)
    return .handwriting(imageFilePath: relativePath)
}

private func persistSpeechResponse(
    _ userResponse: UserResponse,
    speechRecordingURL: URL?,
    assetStore: AssetStore
) async throws -> UserResponse {
    guard case .speech = userResponse else {
        return userResponse
    }

    guard let speechRecordingURL else {
        throw CocoaError(.fileNoSuchFile)
    }

    let fileExtension = speechRecordingURL.pathExtension.isEmpty ? "caf" : speechRecordingURL.pathExtension
    let relativePath = try await assetStore.moveReviewFile(
        speechRecordingURL,
        .speech(fileExtension: fileExtension)
    )
    return .speech(audioFilePath: relativePath)
}

private func fallbackEvaluatorConfig(from config: EvaluatorConfig) -> EvaluatorConfig {
    let fallbackChain = config.evaluatorChain.filter { $0 != .speechMatch }
    return EvaluatorConfig(
        evaluatorChain: fallbackChain.isEmpty ? [.fuzzyMatch] : fallbackChain,
        fuzzyThreshold: config.fuzzyThreshold
    )
}
