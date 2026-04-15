import ComposableArchitecture
import Core
import SharedUI
import SwiftUI

struct ReviewView: View {
    @Bindable var store: StoreOf<ReviewFeature>

    init(store: StoreOf<ReviewFeature>) {
        self.store = store
    }

    var body: some View {
        ZStack {
            AppColor.background.ignoresSafeArea()

            if store.isLoading {
                ProgressView()
            } else if let error = store.loadError {
                EmptyState(
                    icon: "exclamationmark.triangle",
                    title: "Couldn't load session",
                    subtitle: error,
                    actionTitle: "Try Again"
                ) {
                    store.send(.onAppear)
                }
            } else if store.cards.isEmpty {
                VStack(spacing: AppSpacing.md) {
                    EmptyState(
                        icon: "checkmark.circle",
                        title: "All caught up!",
                        subtitle: "No cards are due for review right now."
                    )
                    if let nextDue = store.nextDueDate {
                        Text("Next review: \(nextDue, style: .relative)")
                            .font(AppFont.caption)
                            .foregroundStyle(AppColor.textTertiary)
                    }
                }
            } else if store.isSessionComplete {
                ReviewCompleteView(
                    summary: ReviewSessionSummary(
                        cardsReviewed: store.totalAnswered,
                        correctCount: store.correctCount,
                        totalXP: store.totalXP
                    ),
                    onDismiss: { store.send(.dismissTapped) }
                )
                .transition(.opacity)
            } else if let card = store.currentCard {
                reviewContent(card: card)
                    .id(store.currentIndex)
                    .transition(.asymmetric(
                        insertion: .move(edge: .trailing).combined(with: .opacity),
                        removal: .move(edge: .leading).combined(with: .opacity)
                    ))
            }
        }
        .navigationTitle(store.deckName)
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("End") {
                    store.send(.dismissTapped)
                }
                .foregroundStyle(AppColor.textSecondary)
            }

            if !store.isSessionComplete && !store.cards.isEmpty {
                ToolbarItem(placement: .principal) {
                    XPCounter(value: store.totalXP, style: .compact)
                }
            }
        }
        .animation(.easeInOut(duration: 0.25), value: store.currentIndex)
        .animation(.easeInOut(duration: 0.3), value: store.isSessionComplete)
        .onAppear { store.send(.onAppear) }
    }

    @ViewBuilder
    private func reviewContent(card: ReviewCard) -> some View {
        VStack(spacing: 0) {
            // Progress bar
            ProgressBar(
                value: Double(store.currentIndex),
                total: Double(store.cards.count),
                style: .primary,
                height: 6
            )
            .padding(.horizontal, AppSpacing.screenPadding)
            .padding(.top, AppSpacing.sm)

            // Card count
            Text("\(store.currentIndex + 1) of \(store.cards.count)")
                .font(AppFont.caption)
                .foregroundStyle(AppColor.textTertiary)
                .padding(.top, AppSpacing.xs)

            Spacer()

            // Prompt
            CardPromptView(
                items: card.prompt,
                templateName: card.templateName,
                isTTSPlaying: store.isTTSPlaying,
                onPlayAudio: { text in store.send(.ttsPlayTapped(text: text)) },
                onStopAudio: { store.send(.ttsStopTapped) }
            )

            Spacer()

            // Response area
            VStack(spacing: AppSpacing.md) {
                responseView(card: card)

                if let interactionErrorMessage = store.interactionErrorMessage {
                    VStack(spacing: AppSpacing.sm) {
                        Text(interactionErrorMessage)
                            .font(AppFont.caption)
                            .foregroundStyle(AppColor.gradeIncorrect)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, AppSpacing.xl)

                        if card.responseMode == .handwrite {
                            GhostButton("Type instead", icon: "keyboard", size: .small) {
                                store.send(.typeInsteadTapped)
                            }
                        }
                    }
                }
            }
            .padding(.bottom, AppSpacing.xl)
        }
        .overlay {
            if store.showingFeedback, let grade = store.currentGrade {
                if store.requiresManualSelfGrade {
                    Color.black.opacity(0.2)
                        .ignoresSafeArea()

                    SelfGradePromptView(
                        feedback: grade.feedback,
                        expectedAnswer: card.expectedAnswer,
                        onCorrect: { store.send(.selfGradeSubmitted(true)) },
                        onIncorrect: { store.send(.selfGradeSubmitted(false)) }
                    )
                } else {
                    Color.black.opacity(0.2)
                        .ignoresSafeArea()
                        .onTapGesture { store.send(.nextCard) }

                    ReviewFeedbackView(
                        grade: grade,
                        xpEarned: grade.correct ? card.xpValue * grade.score : 0,
                        onTap: { store.send(.nextCard) }
                    )
                }
            }
        }
        .animation(.easeInOut(duration: 0.3), value: store.showingFeedback)
    }

    @ViewBuilder
    private func responseView(card: ReviewCard) -> some View {
        switch card.responseMode {
        case .recall:
            RecallResponseView(
                expectedAnswer: card.expectedAnswer,
                onRecall: { correct in store.send(.recallTapped(correct: correct)) }
            )

        case .select:
            let allOptions = ([card.expectedAnswer] + card.distractors).shuffled()
            SelectResponseView(
                options: allOptions,
                selectedOption: store.selectedOption,
                grade: store.showingFeedback ? store.currentGrade : nil,
                isEvaluating: store.isEvaluating,
                expectedAnswer: card.expectedAnswer,
                onSelect: { store.send(.optionSelected($0)) },
                onSubmit: { store.send(.submitTapped) }
            )

        case .type:
            TypeResponseView(
                hint: card.hint,
                text: store.compositionText,
                isEvaluating: store.isEvaluating,
                onTextChanged: { store.send(.compositionTextChanged($0)) },
                onSubmit: { store.send(.compositionSubmitted) }
            )

        #if canImport(PencilKit) && canImport(UIKit)
        case .handwrite:
            VStack(spacing: AppSpacing.sm) {
                if let hint = card.hint {
                    Text(hint)
                        .font(.system(.title2, design: .monospaced))
                        .foregroundStyle(AppColor.textSecondary)
                        .tracking(2)
                }

                HandwriteResponseView(
                    isEvaluating: store.isEvaluating,
                    canvasHasStrokes: store.canvasHasStrokes,
                    recognizedText: store.recognizedText,
                    onCanvasUpdated: { hasStrokes in
                        store.send(.canvasUpdated(hasStrokes: hasStrokes))
                    },
                    onSubmit: { imageData in
                        store.send(.handwriteSubmitted(imageData: imageData))
                    }
                )
            }
        #endif

        case .speak:
            SpeakResponseView(
                isRecording: store.isRecording,
                isEvaluating: store.isEvaluating,
                recognizedText: store.speechTranscription,
                permissionDenied: store.speechPermissionDenied,
                fallbackText: store.speechFallbackText,
                onRecordTapped: { store.send(.recordTapped) },
                onFallbackTextChanged: { store.send(.speechFallbackTextChanged($0)) },
                onFallbackSubmit: { store.send(.speechFallbackSubmitted) }
            )

        case .compose:
            ComposeResponseView(
                instruction: composeInstruction(for: card),
                compositionText: store.compositionText,
                isEvaluating: store.isEvaluating,
                onTextChanged: { store.send(.compositionTextChanged($0)) },
                onSubmit: { store.send(.compositionSubmitted) }
            )

        default:
            // Other modes are scaffolded in the data model but not implemented here yet.
            EmptyState(
                icon: "hammer",
                title: "Coming soon",
                subtitle: "\(card.responseMode.rawValue.capitalized) mode is not yet available."
            )
        }
    }

    private func composeInstruction(for card: ReviewCard) -> String {
        let targetWord = card.expectedAnswer
        switch card.templateName.lowercased() {
        case let name where name.contains("sentence"):
            return "Write a sentence using the word '\(targetWord)'"
        case let name where name.contains("explain"):
            return "Explain in your own words: \(targetWord)"
        default:
            return "Write your answer for '\(targetWord)'"
        }
    }
}
