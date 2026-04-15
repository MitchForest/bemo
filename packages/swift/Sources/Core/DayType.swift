/// How a calendar day is classified for streak purposes.
public enum DayType: String, Sendable, Equatable, Hashable, Codable, CaseIterable {
    /// User intends to hit their XP target. Missing it breaks the streak.
    case goal
    /// User is planning to be away. Streak is protected.
    case freeze
    /// Default — streak already broken or not yet started.
    case rest
}
