import Foundation

/// FSRS 6.x model parameters (21 weights) and scheduling constants.
public struct FSRSParameters: Sendable, Equatable {
    /// The 21 model weights (w0–w20).
    public let weights: [Double]

    /// Target recall probability (default 0.9).
    public let desiredRetention: Double

    /// Maximum interval in days (default 36500 ≈ 100 years).
    public let maximumInterval: Int

    /// Derived decay constant from w20.
    public var decay: Double { -weights[20] }

    /// Derived factor for retrievability/interval calculation.
    public var factor: Double { pow(0.9, 1.0 / decay) - 1.0 }

    public init(
        weights: [Double] = Self.defaultWeights,
        desiredRetention: Double = 0.9,
        maximumInterval: Int = 36500
    ) {
        precondition(weights.count == 21, "FSRS 6.x requires exactly 21 weights")
        self.weights = weights
        self.desiredRetention = desiredRetention
        self.maximumInterval = maximumInterval
    }

    // MARK: - Constants

    public static let stabilityMin: Double = 0.001
    public static let difficultyMin: Double = 1.0
    public static let difficultyMax: Double = 10.0

    /// Default weights from the py-fsrs reference implementation.
    public static let defaultWeights: [Double] = [
        0.212,    // w0  — initial stability for Again
        1.2931,   // w1  — initial stability for Hard
        2.3065,   // w2  — initial stability for Good
        8.2956,   // w3  — initial stability for Easy
        6.4133,   // w4  — initial difficulty base
        0.8334,   // w5  — initial difficulty rating scale
        3.0194,   // w6  — next difficulty delta scale
        0.001,    // w7  — mean reversion weight
        1.8722,   // w8  — recall stability growth base
        0.1666,   // w9  — recall stability power
        0.796,    // w10 — recall retrievability scale
        1.4835,   // w11 — forget stability base
        0.0614,   // w12 — forget difficulty power
        0.2629,   // w13 — forget stability power
        1.6483,   // w14 — forget retrievability scale
        0.6014,   // w15 — hard penalty
        1.8729,   // w16 — easy bonus
        0.5425,   // w17 — short-term stability base
        0.0912,   // w18 — short-term stability offset
        0.0658,   // w19 — short-term stability decay
        0.1542   // w20 — decay (used as -w20 for power law)
    ]

    public static let `default` = Self()
}
