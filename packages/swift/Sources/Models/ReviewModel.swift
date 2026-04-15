import Core
import Foundation
import SwiftData

/// A single review event — the user answered a card and was graded.
@Model
public final class ReviewModel {
    public var card: CardModel?

    public var timestamp: Date

    /// JSON-encoded `UserResponse`.
    public var userResponseData: Data

    // MARK: - Grade fields

    public var gradeCorrect: Bool
    public var gradeScore: Double
    public var gradeFeedback: String
    public var gradeConfidence: Double

    /// XP earned from this review.
    public var xpEarned: Double

    /// Which FSRS rating was applied.
    public var ratingRaw: Int

    public init(
        timestamp: Date = .now,
        userResponseData: Data,
        gradeCorrect: Bool,
        gradeScore: Double,
        gradeFeedback: String = "",
        gradeConfidence: Double = 1.0,
        xpEarned: Double = 0.0,
        ratingRaw: Int = Rating.good.rawValue
    ) {
        self.timestamp = timestamp
        self.userResponseData = userResponseData
        self.gradeCorrect = gradeCorrect
        self.gradeScore = gradeScore
        self.gradeFeedback = gradeFeedback
        self.gradeConfidence = gradeConfidence
        self.xpEarned = xpEarned
        self.ratingRaw = ratingRaw
    }
}

extension ReviewModel {
    public func decodedUserResponse() throws -> UserResponse {
        try ModelDataCodec.decode(
            UserResponse.self,
            from: userResponseData,
            model: "ReviewModel",
            field: "userResponseData"
        )
    }

    public func decodedResponseMode() throws -> ResponseMode {
        try decodedUserResponse().responseMode
    }

    public func decodedRating() throws -> Rating {
        try ModelDataCodec.decodeEnum(
            Rating.self,
            rawValue: ratingRaw,
            model: "ReviewModel",
            field: "ratingRaw"
        )
    }

    /// Convenience initializer from domain types.
    public convenience init(
        userResponse: UserResponse,
        grade: Grade,
        rating: Rating,
        xpEarned: Double
    ) throws {
        self.init(
            userResponseData: try ModelDataCodec.encode(
                userResponse,
                model: "ReviewModel",
                field: "userResponseData"
            ),
            gradeCorrect: grade.correct,
            gradeScore: grade.score,
            gradeFeedback: grade.feedback,
            gradeConfidence: grade.confidence,
            xpEarned: xpEarned,
            ratingRaw: rating.rawValue
        )
    }
}
