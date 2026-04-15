import Core
import Foundation
import SwiftData

/// A single item in a card's prompt display.
public struct PromptItem: Sendable, Equatable {
    /// The field name (e.g. "definition", "problem").
    public var label: String

    /// The rendered text value.
    public var value: String

    /// How this field should be rendered.
    public var modality: SlotModality

    public init(label: String, value: String, modality: SlotModality) {
        self.label = label
        self.value = value
        self.modality = modality
    }
}

/// Sendable snapshot of a card ready for review, crossing the actor boundary.
/// Contains everything the UI needs — no further DB calls during the review session.
public struct ReviewCard: Sendable, Equatable, Identifiable {
    /// The CardModel's persistent identifier (for persisting review results back).
    public var id: PersistentIdentifier

    /// Rendered prompt content from the card template's slots.
    public var prompt: [PromptItem]

    /// How the user responds to this card.
    public var responseMode: ResponseMode

    /// The expected answer text (for evaluator comparison).
    public var expectedAnswer: String

    /// XP awarded for a perfect score.
    public var xpValue: Double

    /// Human-readable template name (e.g. "Recall", "Handwrite the Word").
    public var templateName: String

    /// Distractor options for Select mode (empty for other modes).
    public var distractors: [String]

    /// Current FSRS scheduling state (needed to call the scheduler after grading).
    public var cardState: CardState

    /// The evaluator configuration from the card template.
    public var evaluatorConfig: EvaluatorConfig

    /// Current scaffolding state for adaptive difficulty.
    public var scaffoldingState: ScaffoldingState

    /// Whether the deck has scaffolding enabled.
    public var scaffoldingEnabled: Bool

    /// Highest scaffold level this template can truthfully support.
    public var maxDifficultyLevel: DifficultyLevel

    /// First-letter hint for cued-recall (level 2) cards, nil for other levels.
    public var hint: String?

    public init(
        id: PersistentIdentifier,
        prompt: [PromptItem],
        responseMode: ResponseMode,
        expectedAnswer: String,
        xpValue: Double,
        templateName: String,
        distractors: [String] = [],
        cardState: CardState,
        evaluatorConfig: EvaluatorConfig,
        scaffoldingState: ScaffoldingState = ScaffoldingState(),
        scaffoldingEnabled: Bool = true,
        maxDifficultyLevel: DifficultyLevel = .productiveUse,
        hint: String? = nil
    ) {
        self.id = id
        self.prompt = prompt
        self.responseMode = responseMode
        self.expectedAnswer = expectedAnswer
        self.xpValue = xpValue
        self.templateName = templateName
        self.distractors = distractors
        self.cardState = cardState
        self.evaluatorConfig = evaluatorConfig
        self.scaffoldingState = scaffoldingState
        self.scaffoldingEnabled = scaffoldingEnabled
        self.maxDifficultyLevel = maxDifficultyLevel
        self.hint = hint
    }
}

/// Summary of a completed review session.
struct ReviewSessionSummary: Sendable, Equatable {
    var cardsReviewed: Int
    var correctCount: Int
    var totalXP: Double

    var accuracy: Double {
        guard cardsReviewed > 0 else { return 0 }
        return Double(correctCount) / Double(cardsReviewed)
    }

    init(cardsReviewed: Int, correctCount: Int, totalXP: Double) {
        self.cardsReviewed = cardsReviewed
        self.correctCount = correctCount
        self.totalXP = totalXP
    }
}
