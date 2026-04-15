import Core
import Foundation

/// Wraps an inner scheduler (typically FSRSScheduler) and adds difficulty-level
/// promotion/demotion. FSRS handles *when* to review; scaffolding handles *how hard*.
///
/// The inner scheduler's output is passed through unchanged — scaffolding is purely additive.
public struct ScaffoldedScheduler: SchedulerProtocol {
    private let inner: any SchedulerProtocol

    public init(wrapping inner: any SchedulerProtocol) {
        self.inner = inner
    }

    // MARK: - SchedulerProtocol conformance (FSRS-only path)

    public func schedule(cardState: CardState, rating: Rating, now: Date) -> SchedulingOutput {
        inner.schedule(cardState: cardState, rating: rating, now: now)
    }

    // MARK: - Scaffolding-aware scheduling

    /// Schedule a review with scaffolding: delegates interval math to the inner scheduler,
    /// then applies promotion/demotion rules to the scaffolding state.
    public func scheduleWithScaffolding(
        cardState: CardState,
        rating: Rating,
        wasCorrect: Bool,
        scaffolding: ScaffoldingState,
        maxDifficultyLevel: DifficultyLevel = .productiveUse,
        now: Date
    ) -> ScaffoldedOutput {
        let fsrsOutput = inner.schedule(cardState: cardState, rating: rating, now: now)

        var updatedScaffolding = scaffolding
        updatedScaffolding.recordReview(
            correct: wasCorrect,
            maximumDifficultyLevel: maxDifficultyLevel
        )

        return ScaffoldedOutput(
            schedulingOutput: fsrsOutput,
            scaffoldingState: updatedScaffolding
        )
    }
}
