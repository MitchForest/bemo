import Core
import Foundation

/// FSRS 6.x scheduler — state machine over the pure algorithm.
/// Handles card phase transitions (Learning/Review/Relearning) and learning steps.
public struct FSRSScheduler: SchedulerProtocol {
    public let config: FSRSSchedulerConfig

    public init(config: FSRSSchedulerConfig = .default) {
        self.config = config
    }

    public func schedule(cardState: CardState, rating: Rating, now: Date) -> SchedulingOutput {
        var state = cardState
        let params = config.parameters
        let elapsedDays = elapsedDaysSinceLastReview(state: state, now: now)

        switch state.phase {
        case .new, .learning:
            scheduleLearningSide(state: &state, rating: rating, elapsedDays: elapsedDays, params: params)
            let interval = learningInterval(state: &state, rating: rating, steps: config.learningSteps, params: params)
            state.lastReview = now
            state.nextDue = now.addingTimeInterval(interval)
            return SchedulingOutput(cardState: state)

        case .review:
            scheduleReviewSide(state: &state, rating: rating, elapsedDays: elapsedDays, params: params)
            let interval = reviewInterval(state: &state, rating: rating, params: params)
            state.lastReview = now
            state.nextDue = now.addingTimeInterval(interval)
            return SchedulingOutput(cardState: state)

        case .relearning:
            scheduleRelearningSide(
                state: &state,
                rating: rating,
                elapsedDays: elapsedDays,
                params: params
            )
            let interval = learningInterval(
                state: &state,
                rating: rating,
                steps: config.relearningSteps,
                params: params
            )
            state.lastReview = now
            state.nextDue = now.addingTimeInterval(interval)
            return SchedulingOutput(cardState: state)
        }
    }

    // MARK: - Stability & difficulty updates

    private func scheduleLearningSide(
        state: inout CardState,
        rating: Rating,
        elapsedDays: Double?,
        params: FSRSParameters
    ) {
        if state.stability == 0 || state.phase == .new {
            // First review — initialize stability and difficulty
            state.stability = FSRSAlgorithm.initialStability(rating: rating, params: params)
            state.difficulty = FSRSAlgorithm.initialDifficulty(rating: rating, params: params)
            state.phase = .learning
            if state.step == nil { state.step = 0 }
        } else if let elapsed = elapsedDays, elapsed < 1 {
            state.stability = FSRSAlgorithm.shortTermStability(
                stability: state.stability, rating: rating, params: params
            )
            state.difficulty = FSRSAlgorithm.nextDifficulty(
                current: state.difficulty, rating: rating, params: params
            )
        } else {
            let retrievability = FSRSAlgorithm.retrievability(
                elapsedDays: elapsedDays ?? 0, stability: state.stability, params: params
            )
            state.stability = FSRSAlgorithm.nextStability(
                difficulty: state.difficulty, stability: state.stability,
                retrievability: retrievability, rating: rating, params: params
            )
            state.difficulty = FSRSAlgorithm.nextDifficulty(
                current: state.difficulty, rating: rating, params: params
            )
        }
    }

    private func scheduleReviewSide(
        state: inout CardState,
        rating: Rating,
        elapsedDays: Double?,
        params: FSRSParameters
    ) {
        if let elapsed = elapsedDays, elapsed < 1 {
            state.stability = FSRSAlgorithm.shortTermStability(
                stability: state.stability, rating: rating, params: params
            )
        } else {
            let retrievability = FSRSAlgorithm.retrievability(
                elapsedDays: elapsedDays ?? 0, stability: state.stability, params: params
            )
            state.stability = FSRSAlgorithm.nextStability(
                difficulty: state.difficulty, stability: state.stability,
                retrievability: retrievability, rating: rating, params: params
            )
        }
        state.difficulty = FSRSAlgorithm.nextDifficulty(
            current: state.difficulty, rating: rating, params: params
        )
    }

    private func scheduleRelearningSide(
        state: inout CardState,
        rating: Rating,
        elapsedDays: Double?,
        params: FSRSParameters
    ) {
        if let elapsed = elapsedDays, elapsed < 1 {
            state.stability = FSRSAlgorithm.shortTermStability(
                stability: state.stability, rating: rating, params: params
            )
            state.difficulty = FSRSAlgorithm.nextDifficulty(
                current: state.difficulty, rating: rating, params: params
            )
        } else {
            let retrievability = FSRSAlgorithm.retrievability(
                elapsedDays: elapsedDays ?? 0, stability: state.stability, params: params
            )
            state.stability = FSRSAlgorithm.nextStability(
                difficulty: state.difficulty, stability: state.stability,
                retrievability: retrievability, rating: rating, params: params
            )
            state.difficulty = FSRSAlgorithm.nextDifficulty(
                current: state.difficulty, rating: rating, params: params
            )
        }
    }

    // MARK: - Interval calculation

    /// Returns the next interval in seconds for Learning/Relearning cards.
    private func learningInterval(
        state: inout CardState,
        rating: Rating,
        steps: [TimeInterval],
        params: FSRSParameters
    ) -> TimeInterval {
        let currentStep = state.step ?? 0

        // If no steps configured, or card has advanced past all steps and is graduating
        if steps.isEmpty || (currentStep >= steps.count && rating != .again) {
            state.phase = .review
            state.step = nil
            let days = FSRSAlgorithm.nextInterval(stability: state.stability, params: params)
            updateRepsAndLapses(state: &state, rating: rating)
            return Double(days) * 86400.0
        }

        switch rating {
        case .again:
            state.step = 0
            if rating == .again && state.phase == .learning {
                state.lapses += 1
            }
            return steps[0]

        case .hard:
            // Stay at current step, use interpolated interval
            if currentStep == 0 && steps.count == 1 {
                return steps[0] * 1.5
            } else if currentStep == 0 && steps.count >= 2 {
                return (steps[0] + steps[1]) / 2.0
            } else {
                return steps[currentStep]
            }

        case .good:
            if currentStep + 1 >= steps.count {
                // Graduate to Review
                state.phase = .review
                state.step = nil
                state.reps += 1
                let days = FSRSAlgorithm.nextInterval(stability: state.stability, params: params)
                return Double(days) * 86400.0
            } else {
                state.step = currentStep + 1
                return steps[currentStep + 1]
            }

        case .easy:
            // Immediately graduate to Review
            state.phase = .review
            state.step = nil
            state.reps += 1
            let days = FSRSAlgorithm.nextInterval(stability: state.stability, params: params)
            return Double(days) * 86400.0
        }
    }

    /// Returns the next interval in seconds for Review-state cards.
    private func reviewInterval(
        state: inout CardState,
        rating: Rating,
        params: FSRSParameters
    ) -> TimeInterval {
        switch rating {
        case .again:
            state.lapses += 1
            if config.relearningSteps.isEmpty {
                let days = FSRSAlgorithm.nextInterval(stability: state.stability, params: params)
                return Double(days) * 86400.0
            } else {
                state.phase = .relearning
                state.step = 0
                return config.relearningSteps[0]
            }

        case .hard, .good, .easy:
            state.reps += 1
            let days = FSRSAlgorithm.nextInterval(stability: state.stability, params: params)
            return Double(days) * 86400.0
        }
    }

    // MARK: - Helpers

    /// Elapsed days since last review, using floor (integer days) to match
    /// the py-fsrs reference.
    /// The FSRS algorithm was tuned with integer elapsed days, so we preserve that behavior.
    private func elapsedDaysSinceLastReview(state: CardState, now: Date) -> Double? {
        guard let lastReview = state.lastReview else { return nil }
        let seconds = now.timeIntervalSince(lastReview)
        return Double(max(0, Int(seconds / 86400.0)))
    }

    private func updateRepsAndLapses(state: inout CardState, rating: Rating) {
        if rating == .again {
            state.lapses += 1
        } else {
            state.reps += 1
        }
    }
}
