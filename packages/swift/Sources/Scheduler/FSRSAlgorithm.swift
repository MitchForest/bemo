import Foundation
import Core

/// Pure FSRS 6.x math functions. No state, no I/O — just numbers in, numbers out.
/// Ported from the py-fsrs reference implementation (MIT license).
public enum FSRSAlgorithm {

    // MARK: - Initial values (first review of a new card)

    /// Initial stability for a given first-review rating.
    /// Maps to weights[0..3] for Again/Hard/Good/Easy.
    public static func initialStability(rating: Rating, params: FSRSParameters) -> Double {
        let initialStability = params.weights[rating.rawValue - 1]
        return clampStability(initialStability)
    }

    /// Initial difficulty for a given first-review rating.
    public static func initialDifficulty(rating: Rating, params: FSRSParameters) -> Double {
        let initialDifficulty = params.weights[4] - exp(params.weights[5] * Double(rating.rawValue - 1)) + 1
        return clampDifficulty(initialDifficulty)
    }

    // MARK: - Next values (subsequent reviews)

    /// Updated difficulty after a review.
    /// Uses mean reversion toward D0(Easy) to prevent difficulty from drifting too far.
    public static func nextDifficulty(
        current difficulty: Double,
        rating: Rating,
        params: FSRSParameters
    ) -> Double {
        let d0Easy = initialDifficultyUnclamped(rating: .easy, params: params)
        let deltaDifficulty = -(params.weights[6] * Double(rating.rawValue - 3))
        let linearDamped = (10.0 - difficulty) * deltaDifficulty / 9.0
        let next = params.weights[7] * d0Easy + (1.0 - params.weights[7]) * (difficulty + linearDamped)
        return clampDifficulty(next)
    }

    /// Next stability after a successful recall (rating Hard, Good, or Easy).
    public static func nextRecallStability(
        difficulty: Double,
        stability: Double,
        retrievability: Double,
        rating: Rating,
        params: FSRSParameters
    ) -> Double {
        let hardPenalty = rating == .hard ? params.weights[15] : 1.0
        let easyBonus = rating == .easy ? params.weights[16] : 1.0

        let next = stability * (
            1.0
            + exp(params.weights[8])
            * (11.0 - difficulty)
            * pow(stability, -params.weights[9])
            * (exp((1.0 - retrievability) * params.weights[10]) - 1.0)
            * hardPenalty
            * easyBonus
        )
        return clampStability(next)
    }

    /// Next stability after a lapse (rating Again).
    public static func nextForgetStability(
        difficulty: Double,
        stability: Double,
        retrievability: Double,
        params: FSRSParameters
    ) -> Double {
        let longTerm = params.weights[11]
            * pow(difficulty, -params.weights[12])
            * (pow(stability + 1.0, params.weights[13]) - 1.0)
            * exp((1.0 - retrievability) * params.weights[14])

        let shortTerm = stability / exp(params.weights[17] * params.weights[18])

        return clampStability(min(longTerm, shortTerm))
    }

    /// Stability update for same-day reviews (elapsed < 1 day).
    public static func shortTermStability(
        stability: Double,
        rating: Rating,
        params: FSRSParameters
    ) -> Double {
        var multiplier = exp(params.weights[17] * (Double(rating.rawValue) - 3.0 + params.weights[18]))
            * pow(stability, -params.weights[19])

        // For Good and Easy, the multiplier must be at least 1.0 (stability can't decrease).
        if rating == .good || rating == .easy {
            multiplier = max(multiplier, 1.0)
        }

        return clampStability(stability * multiplier)
    }

    /// Dispatches to recall or forget stability based on rating.
    public static func nextStability(
        difficulty: Double,
        stability: Double,
        retrievability: Double,
        rating: Rating,
        params: FSRSParameters
    ) -> Double {
        if rating == .again {
            return nextForgetStability(
                difficulty: difficulty,
                stability: stability,
                retrievability: retrievability,
                params: params
            )
        } else {
            return nextRecallStability(
                difficulty: difficulty,
                stability: stability,
                retrievability: retrievability,
                rating: rating,
                params: params
            )
        }
    }

    // MARK: - Retrievability

    /// Predicted probability of recall after `elapsedDays` since last review.
    public static func retrievability(
        elapsedDays: Double,
        stability: Double,
        params: FSRSParameters
    ) -> Double {
        guard stability > 0, elapsedDays >= 0 else { return 0 }
        return pow(1.0 + params.factor * elapsedDays / stability, params.decay)
    }

    // MARK: - Interval

    /// Compute the next review interval in whole days from a given stability.
    public static func nextInterval(stability: Double, params: FSRSParameters) -> Int {
        let raw = (stability / params.factor)
            * (pow(params.desiredRetention, 1.0 / params.decay) - 1.0)
        let rounded = Int(round(raw))
        return min(max(rounded, 1), params.maximumInterval)
    }

    // MARK: - Internal helpers

    /// Initial difficulty without clamping (needed for mean reversion target).
    static func initialDifficultyUnclamped(rating: Rating, params: FSRSParameters) -> Double {
        params.weights[4] - exp(params.weights[5] * Double(rating.rawValue - 1)) + 1
    }

    static func clampStability(_ stability: Double) -> Double {
        max(stability, FSRSParameters.stabilityMin)
    }

    static func clampDifficulty(_ difficulty: Double) -> Double {
        min(max(difficulty, FSRSParameters.difficultyMin), FSRSParameters.difficultyMax)
    }
}
