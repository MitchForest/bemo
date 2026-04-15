import Core
import Foundation
import SwiftData

/// One record per calendar day the user has interacted with the app.
/// Source of truth for streak computation — streaks are derived, never stored.
@Model
public final class DayRecordModel {
    #Unique<DayRecordModel>([\.dateString])

    /// ISO date string (yyyy-MM-dd) in user's local time zone. Used as the unique key.
    public var dateString: String

    /// How this day is classified for streak purposes.
    public var dayTypeRaw: String

    /// Total XP earned on this day.
    public var xpEarned: Double

    /// Whether the daily goal was met.
    public var goalMet: Bool

    /// Total cards reviewed on this day.
    public var cardsReviewed: Int

    /// Number of review sessions on this day.
    public var sessionCount: Int

    /// Whether this day was restored via streak repair.
    public var repaired: Bool

    public init(
        dateString: String,
        dayTypeRaw: String = DayType.goal.rawValue,
        xpEarned: Double = 0,
        goalMet: Bool = false,
        cardsReviewed: Int = 0,
        sessionCount: Int = 0,
        repaired: Bool = false
    ) {
        self.dateString = dateString
        self.dayTypeRaw = dayTypeRaw
        self.xpEarned = xpEarned
        self.goalMet = goalMet
        self.cardsReviewed = cardsReviewed
        self.sessionCount = sessionCount
        self.repaired = repaired
    }
}

extension DayRecordModel {
    public func decodedDayType() throws -> DayType {
        try ModelDataCodec.decodeEnum(
            DayType.self,
            rawValue: dayTypeRaw,
            model: "DayRecordModel",
            field: "dayTypeRaw"
        )
    }

    public func setDayType(_ dayType: DayType) {
        dayTypeRaw = dayType.rawValue
    }
}
