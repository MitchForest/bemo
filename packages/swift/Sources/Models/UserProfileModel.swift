import Foundation
import SwiftData

/// The local user profile. Single-device, single-user — one row in the database.
@Model
public final class UserProfileModel {
    public var displayName: String

    /// Daily XP target. Default 15.
    public var dailyXPGoal: Int

    /// JSON-encoded `UserPreferences`. Nil means use defaults.
    public var preferencesJSON: String?

    public var createdAt: Date

    public init(
        displayName: String = "",
        dailyXPGoal: Int = 15,
        preferencesJSON: String? = nil,
        createdAt: Date = .now
    ) {
        self.displayName = displayName
        self.dailyXPGoal = dailyXPGoal
        self.preferencesJSON = preferencesJSON
        self.createdAt = createdAt
    }
}
