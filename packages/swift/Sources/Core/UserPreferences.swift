import Foundation

/// User-configurable preferences persisted as JSON on UserProfile.
public struct UserPreferences: Sendable, Equatable, Codable {
    private enum CodingKeys: String, CodingKey {
        case dailyXPGoal
        case sessionCardLimit
        case startingDifficultyLevel
        case autoplayAudio
        case preferHandwriting
        case hapticsEnabled
        case soundEffectsEnabled
    }

    /// Daily XP target (5–100). Default 15.
    public var dailyXPGoal: Int

    /// Maximum cards per review session. Default 20.
    public var sessionCardLimit: Int

    /// Difficulty level for new cards (1 = recognition, 2 = cued recall). Default 1.
    public var startingDifficultyLevel: Int

    /// Automatically play audio prompts when a card is presented.
    public var autoplayAudio: Bool

    /// Default to handwriting when both handwrite and type are available.
    public var preferHandwriting: Bool

    /// Enable haptic feedback on correct/incorrect answers and milestones.
    public var hapticsEnabled: Bool

    /// Enable sound effects on correct/incorrect answers.
    public var soundEffectsEnabled: Bool

    public init(
        dailyXPGoal: Int = 15,
        sessionCardLimit: Int = 20,
        startingDifficultyLevel: Int = 1,
        autoplayAudio: Bool = true,
        preferHandwriting: Bool = true,
        hapticsEnabled: Bool = true,
        soundEffectsEnabled: Bool = true
    ) {
        self.dailyXPGoal = dailyXPGoal
        self.sessionCardLimit = sessionCardLimit
        self.startingDifficultyLevel = startingDifficultyLevel
        self.autoplayAudio = autoplayAudio
        self.preferHandwriting = preferHandwriting
        self.hapticsEnabled = hapticsEnabled
        self.soundEffectsEnabled = soundEffectsEnabled
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            dailyXPGoal: try container.decodeIfPresent(Int.self, forKey: .dailyXPGoal) ?? 15,
            sessionCardLimit: try container.decodeIfPresent(Int.self, forKey: .sessionCardLimit) ?? 20,
            startingDifficultyLevel: try container.decodeIfPresent(Int.self, forKey: .startingDifficultyLevel) ?? 1,
            autoplayAudio: try container.decodeIfPresent(Bool.self, forKey: .autoplayAudio) ?? true,
            preferHandwriting: try container.decodeIfPresent(Bool.self, forKey: .preferHandwriting) ?? true,
            hapticsEnabled: try container.decodeIfPresent(Bool.self, forKey: .hapticsEnabled) ?? true,
            soundEffectsEnabled: try container.decodeIfPresent(Bool.self, forKey: .soundEffectsEnabled) ?? true
        )
    }
}
