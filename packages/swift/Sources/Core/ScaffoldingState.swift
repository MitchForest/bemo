/// Tracks adaptive difficulty state for a card, separate from FSRS scheduling.
/// Cards promote through difficulty levels on consecutive successes and
/// demote on consecutive failures. FSRS handles *when* to review;
/// scaffolding handles *how hard* the review is.
public struct ScaffoldingState: Sendable, Equatable, Hashable, Codable {
    /// Current difficulty level (1–4).
    public var difficultyLevel: DifficultyLevel

    /// Consecutive correct answers at the current difficulty level.
    public var consecutiveSuccesses: Int

    /// Consecutive incorrect answers at the current difficulty level.
    public var consecutiveFailures: Int

    /// Number of consecutive successes required to promote.
    public static let promotionThreshold = 2

    /// Number of consecutive failures required to demote.
    public static let demotionThreshold = 2

    public init(
        difficultyLevel: DifficultyLevel = .recognition,
        consecutiveSuccesses: Int = 0,
        consecutiveFailures: Int = 0
    ) {
        self.difficultyLevel = difficultyLevel
        self.consecutiveSuccesses = consecutiveSuccesses
        self.consecutiveFailures = consecutiveFailures
    }

    /// Clamp an invalid persisted level down to the template's supported ceiling.
    /// When we repair invalid state, reset the counters so the next transition is explicit.
    @discardableResult
    public mutating func clamp(to maximumDifficultyLevel: DifficultyLevel) -> Bool {
        guard difficultyLevel > maximumDifficultyLevel else { return false }
        difficultyLevel = maximumDifficultyLevel
        consecutiveSuccesses = 0
        consecutiveFailures = 0
        return true
    }

    /// Record a review using the evaluator's explicit correctness result.
    @discardableResult
    public mutating func recordReview(
        correct: Bool,
        maximumDifficultyLevel: DifficultyLevel = .productiveUse
    ) -> DifficultyLevel? {
        clamp(to: maximumDifficultyLevel)
        if correct {
            return recordSuccess(maximumDifficultyLevel: maximumDifficultyLevel)
        }
        return recordFailure()
    }

    /// Record a successful review. Returns the new difficulty level if promoted, nil if unchanged.
    @discardableResult
    public mutating func recordSuccess(
        maximumDifficultyLevel: DifficultyLevel = .productiveUse
    ) -> DifficultyLevel? {
        consecutiveSuccesses += 1
        consecutiveFailures = 0

        if consecutiveSuccesses >= Self.promotionThreshold,
           difficultyLevel < maximumDifficultyLevel {
            difficultyLevel = difficultyLevel.promoted
            consecutiveSuccesses = 0
            consecutiveFailures = 0
            return difficultyLevel
        }

        return nil
    }

    /// Record a failed review. Returns the new difficulty level if demoted, nil if unchanged.
    @discardableResult
    public mutating func recordFailure() -> DifficultyLevel? {
        consecutiveFailures += 1
        consecutiveSuccesses = 0

        if consecutiveFailures >= Self.demotionThreshold,
           difficultyLevel > .recognition {
            difficultyLevel = difficultyLevel.demoted
            consecutiveSuccesses = 0
            consecutiveFailures = 0
            return difficultyLevel
        }

        return nil
    }
}
