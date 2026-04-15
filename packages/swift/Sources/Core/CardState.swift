import Foundation

/// The scheduling state of a card, tracked by FSRS.
public struct CardState: Sendable, Equatable, Hashable, Codable {
    /// FSRS difficulty parameter (1.0–10.0).
    public var difficulty: Double

    /// FSRS stability parameter — expected half-life in days.
    public var stability: Double

    /// Number of successful reviews.
    public var reps: Int

    /// Number of times the card lapsed (answered `again` after graduating).
    public var lapses: Int

    /// Date of the last review, or nil if never reviewed.
    public var lastReview: Date?

    /// When the card is next due for review.
    public var nextDue: Date

    /// The card's current learning phase.
    public var phase: CardPhase

    /// Current learning/relearning step index, or nil for Review-phase cards.
    public var step: Int?

    public init(
        difficulty: Double = 5.0,
        stability: Double = 0.0,
        reps: Int = 0,
        lapses: Int = 0,
        lastReview: Date? = nil,
        nextDue: Date = .now,
        phase: CardPhase = .new,
        step: Int? = nil
    ) {
        self.difficulty = difficulty
        self.stability = stability
        self.reps = reps
        self.lapses = lapses
        self.lastReview = lastReview
        self.nextDue = nextDue
        self.phase = phase
        self.step = step
    }
}

/// Where a card sits in the FSRS lifecycle.
public enum CardPhase: String, Sendable, Equatable, Hashable, Codable, CaseIterable {
    /// Never reviewed.
    case new
    /// Currently in the initial learning sequence.
    case learning
    /// Graduated to spaced review.
    case review
    /// Lapsed and re-entering the learning sequence.
    case relearning
}
