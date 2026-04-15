import Core
import Foundation
import SwiftData

/// A reviewable card — produced from an entry + template combination.
/// Carries its own FSRS scheduling state and scaffolding level.
@Model
public final class CardModel {
    public var entry: EntryModel?
    public var template: CardTemplateModel?

    // MARK: - Scaffolding

    /// Current difficulty level for adaptive retrieval (1–4).
    public var difficultyLevelRaw: Int

    /// Consecutive correct answers at the current difficulty level.
    public var consecutiveSuccesses: Int

    /// Consecutive incorrect answers at the current difficulty level.
    public var consecutiveFailures: Int

    // MARK: - FSRS state

    /// FSRS difficulty parameter (1.0–10.0).
    public var fsrsDifficulty: Double

    /// FSRS stability parameter — expected half-life in days.
    public var fsrsStability: Double

    /// Number of successful reviews.
    public var fsrsReps: Int

    /// Number of lapses.
    public var fsrsLapses: Int

    /// Current FSRS phase.
    public var fsrsPhaseRaw: String

    /// Current learning/relearning step index, or nil for Review-phase cards.
    public var fsrsStep: Int?

    /// Date of last review.
    public var lastReview: Date?

    /// When this card is next due.
    public var nextDue: Date

    @Relationship(deleteRule: .cascade, inverse: \ReviewModel.card)
    public var reviews: [ReviewModel] = []

    public var createdAt: Date

    public init(
        difficultyLevelRaw: Int = 1,
        consecutiveSuccesses: Int = 0,
        consecutiveFailures: Int = 0,
        fsrsDifficulty: Double = 5.0,
        fsrsStability: Double = 0.0,
        fsrsReps: Int = 0,
        fsrsLapses: Int = 0,
        fsrsPhaseRaw: String = CardPhase.new.rawValue,
        fsrsStep: Int? = nil,
        lastReview: Date? = nil,
        nextDue: Date = .now,
        createdAt: Date = .now
    ) {
        self.difficultyLevelRaw = difficultyLevelRaw
        self.consecutiveSuccesses = consecutiveSuccesses
        self.consecutiveFailures = consecutiveFailures
        self.fsrsDifficulty = fsrsDifficulty
        self.fsrsStability = fsrsStability
        self.fsrsReps = fsrsReps
        self.fsrsLapses = fsrsLapses
        self.fsrsPhaseRaw = fsrsPhaseRaw
        self.fsrsStep = fsrsStep
        self.lastReview = lastReview
        self.nextDue = nextDue
        self.createdAt = createdAt
    }
}

extension CardModel {
    public func decodedDifficultyLevel() throws -> DifficultyLevel {
        try ModelDataCodec.decodeEnum(
            DifficultyLevel.self,
            rawValue: difficultyLevelRaw,
            model: "CardModel",
            field: "difficultyLevelRaw"
        )
    }

    public func setDifficultyLevel(_ difficultyLevel: DifficultyLevel) {
        difficultyLevelRaw = difficultyLevel.rawValue
    }

    public func decodedFSRSPhase() throws -> CardPhase {
        try ModelDataCodec.decodeEnum(
            CardPhase.self,
            rawValue: fsrsPhaseRaw,
            model: "CardModel",
            field: "fsrsPhaseRaw"
        )
    }

    public func setFSRSPhase(_ phase: CardPhase) {
        fsrsPhaseRaw = phase.rawValue
    }

    /// Reconstruct a `CardState` from the persisted FSRS fields.
    public func decodedCardState() throws -> CardState {
        CardState(
            difficulty: fsrsDifficulty,
            stability: fsrsStability,
            reps: fsrsReps,
            lapses: fsrsLapses,
            lastReview: lastReview,
            nextDue: nextDue,
            phase: try decodedFSRSPhase(),
            step: fsrsStep
        )
    }

    public func setCardState(_ cardState: CardState) {
        fsrsDifficulty = cardState.difficulty
        fsrsStability = cardState.stability
        fsrsReps = cardState.reps
        fsrsLapses = cardState.lapses
        lastReview = cardState.lastReview
        nextDue = cardState.nextDue
        setFSRSPhase(cardState.phase)
        fsrsStep = cardState.step
    }
}
