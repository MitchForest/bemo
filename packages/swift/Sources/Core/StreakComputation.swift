import Foundation

private let streakUTC: TimeZone = TimeZone(secondsFromGMT: 0) ?? .current
private let streakCalendar: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = streakUTC
    return calendar
}()

// MARK: - Sendable Snapshots

/// Lightweight snapshot of a DayRecord for streak computation.
/// Avoids crossing non-Sendable model types across actor boundaries.
public struct DayRecordSnapshot: Sendable, Equatable {
    public var dateString: String
    public var dayType: DayType
    public var goalMet: Bool
    public var xpEarned: Double
    public var repaired: Bool
    public var cardsReviewed: Int
    public var sessionCount: Int

    public init(
        dateString: String,
        dayType: DayType,
        goalMet: Bool,
        xpEarned: Double = 0,
        repaired: Bool = false,
        cardsReviewed: Int = 0,
        sessionCount: Int = 0
    ) {
        self.dateString = dateString
        self.dayType = dayType
        self.goalMet = goalMet
        self.xpEarned = xpEarned
        self.repaired = repaired
        self.cardsReviewed = cardsReviewed
        self.sessionCount = sessionCount
    }
}

/// Result of streak computation — always derived, never stored.
public struct StreakInfo: Sendable, Equatable {
    public var currentStreak: Int
    public var longestStreak: Int
    public var isGoalMetToday: Bool
    public var streakIsAlive: Bool

    public init(
        currentStreak: Int = 0,
        longestStreak: Int = 0,
        isGoalMetToday: Bool = false,
        streakIsAlive: Bool = false
    ) {
        self.currentStreak = currentStreak
        self.longestStreak = longestStreak
        self.isGoalMetToday = isGoalMetToday
        self.streakIsAlive = streakIsAlive
    }
}

// MARK: - Daily Progress

/// Sendable struct for home screen state.
public struct DailyProgress: Sendable, Equatable {
    public var todayXP: Double
    public var dailyGoal: Int
    public var streak: StreakInfo
    public var goalMet: Bool
    public var todayDateString: String

    public init(
        todayXP: Double = 0,
        dailyGoal: Int = 15,
        streak: StreakInfo = StreakInfo(),
        goalMet: Bool = false,
        todayDateString: String = ""
    ) {
        self.todayXP = todayXP
        self.dailyGoal = dailyGoal
        self.streak = streak
        self.goalMet = goalMet
        self.todayDateString = todayDateString
    }
}

/// Status of a single day for the weekly calendar view.
public struct DayStatus: Sendable, Equatable, Identifiable {
    public var id: String { dateString }
    public var dateString: String
    public var dayType: DayType
    public var goalMet: Bool
    public var xpEarned: Double
    public var isToday: Bool
    public var isFuture: Bool

    public init(
        dateString: String,
        dayType: DayType,
        goalMet: Bool,
        xpEarned: Double = 0,
        isToday: Bool = false,
        isFuture: Bool = false
    ) {
        self.dateString = dateString
        self.dayType = dayType
        self.goalMet = goalMet
        self.xpEarned = xpEarned
        self.isToday = isToday
        self.isFuture = isFuture
    }
}

// MARK: - Grace Hour Helper

/// Returns the canonical date string for streak purposes, applying the grace hour.
/// A study session at 1am with graceHour=3 counts toward the previous day.
public func streakDateString(
    for date: Date,
    graceHour: Int = 3,
    timeZone: TimeZone = .current
) -> String {
    var calendar = Calendar.current
    calendar.timeZone = timeZone
    let adjusted = calendar.date(byAdding: .hour, value: -graceHour, to: date) ?? date
    let formatter = DateFormatter()
    formatter.dateFormat = "yyyy-MM-dd"
    formatter.timeZone = timeZone
    return formatter.string(from: adjusted)
}

// MARK: - Streak Computation

/// Compute streak info from day records. Pure function — no I/O.
///
/// - Parameters:
///   - dayRecords: All available day records, in any order.
///   - today: Today's date string (should use `streakDateString` for grace hour).
/// - Returns: Derived streak information.
public func computeStreak(
    dayRecords: [DayRecordSnapshot],
    today: String
) -> StreakInfo {
    guard !dayRecords.isEmpty else {
        return StreakInfo()
    }

    // Build a lookup by date string
    let lookup = Dictionary(dayRecords.map { ($0.dateString, $0) }, uniquingKeysWith: { first, _ in first })

    let todayRecord = lookup[today]
    let isGoalMetToday = todayRecord?.goalMet ?? false

    // If today's record does not exist yet, the streak should still display
    // the carried-forward count from yesterday until the day actually breaks.
    let currentStreakStart = if todayRecord == nil {
        dateStringByAdding(days: -1, to: today)
    } else {
        today
    }

    let currentStreak = walkStreak(from: currentStreakStart, lookup: lookup)

    // Compute longest streak across all records
    let sortedDates = dayRecords.map(\.dateString).sorted()
    let longestStreak = computeLongestStreak(sortedDates: sortedDates, lookup: lookup)

    return StreakInfo(
        currentStreak: currentStreak,
        longestStreak: max(longestStreak, currentStreak),
        isGoalMetToday: isGoalMetToday,
        streakIsAlive: currentStreak > 0
    )
}

// MARK: - Freeze Day Limits

enum FreezeLimits {
    static let maxPerWeek = 2
    static let maxPerMonth = 10
}

public enum FreezeDayResult: Sendable, Equatable {
    case allowed
    case weeklyLimitReached(used: Int)
    case monthlyLimitReached(used: Int)
}

/// Check if a freeze day can be set on the given date.
public func canSetFreezeDay(
    dateString: String,
    dayRecords: [DayRecordSnapshot]
) -> FreezeDayResult {
    // Count freeze days in 7-day window (3 days before, target day, 3 days after)
    let weekDates = (-3...3).map { dateStringByAdding(days: $0, to: dateString) }
    let lookup = Dictionary(dayRecords.map { ($0.dateString, $0) }, uniquingKeysWith: { first, _ in first })

    let weeklyFreezeCount = weekDates.filter { date in
        date != dateString && lookup[date]?.dayType == .freeze
    }.count

    if weeklyFreezeCount >= FreezeLimits.maxPerWeek {
        return .weeklyLimitReached(used: weeklyFreezeCount)
    }

    // Count freeze days in 30-day window (15 days before, target, 14 days after)
    let monthDates = (-15...14).map { dateStringByAdding(days: $0, to: dateString) }
    let monthlyFreezeCount = monthDates.filter { date in
        date != dateString && lookup[date]?.dayType == .freeze
    }.count

    if monthlyFreezeCount >= FreezeLimits.maxPerMonth {
        return .monthlyLimitReached(used: monthlyFreezeCount)
    }

    return .allowed
}

// MARK: - Repair Eligibility

public struct RepairEligibility: Sendable, Equatable {
    public var isEligible: Bool
    public var missedDateString: String?
    public var repairsUsedLast30Days: Int
    public var requiredXP: Double

    public init(
        isEligible: Bool = false,
        missedDateString: String? = nil,
        repairsUsedLast30Days: Int = 0,
        requiredXP: Double = 0
    ) {
        self.isEligible = isEligible
        self.missedDateString = missedDateString
        self.repairsUsedLast30Days = repairsUsedLast30Days
        self.requiredXP = requiredXP
    }
}

/// Check if the user can repair a broken streak.
public func checkRepairEligibility(
    dayRecords: [DayRecordSnapshot],
    today: String,
    dailyGoal: Int
) -> RepairEligibility {
    let lookup = Dictionary(dayRecords.map { ($0.dateString, $0) }, uniquingKeysWith: { first, _ in first })

    let candidateDates = [
        dateStringByAdding(days: -1, to: today),
        dateStringByAdding(days: -2, to: today)
    ]
    let missedDate = candidateDates.first { isRepairableMissedDay($0, today: today, lookup: lookup) }

    guard let missed = missedDate else {
        return RepairEligibility()
    }

    // Count repairs in last 30 days
    let thirtyDaysAgo = dateStringByAdding(days: -30, to: today)
    let repairsUsed = dayRecords.filter { record in
        record.dateString >= thirtyDaysAgo && record.dateString <= today && record.repaired
    }.count

    let isEligible = repairsUsed == 0
    return RepairEligibility(
        isEligible: isEligible,
        missedDateString: missed,
        repairsUsedLast30Days: repairsUsed,
        requiredXP: Double(dailyGoal) * 2.0
    )
}

// MARK: - Milestone Detection

public enum StreakMilestones {
    public static let thresholds: [Int] = [7, 30, 100, 365]

    /// Returns the milestone value if the streak just hit one, nil otherwise.
    public static func milestone(for streak: Int) -> Int? {
        thresholds.first(where: { $0 == streak })
    }
}

// MARK: - Private Helpers

/// Walk backwards from a date counting consecutive contributing days.
private func walkStreak(
    from startDate: String,
    lookup: [String: DayRecordSnapshot]
) -> Int {
    var count = 0
    var current = startDate

    while true {
        if let record = lookup[current] {
            switch record.dayType {
            case .freeze:
                // Freeze days always contribute
                count += 1
            case .goal:
                // Goal days contribute only if met
                if record.goalMet {
                    count += 1
                } else {
                    return count
                }
            case .rest:
                // Rest days always break the streak
                return count
            }
        } else {
            // No record for this date — streak breaks
            return count
        }
        current = dateStringByAdding(days: -1, to: current)
    }
}

/// Compute the longest streak across all sorted dates.
private func computeLongestStreak(
    sortedDates: [String],
    lookup: [String: DayRecordSnapshot]
) -> Int {
    guard let firstDate = sortedDates.first, let lastDate = sortedDates.last else { return 0 }

    var longest = 0
    var current = 0
    var date = firstDate

    while date <= lastDate {
        if let record = lookup[date] {
            let contributes: Bool
            switch record.dayType {
            case .freeze: contributes = true
            case .goal: contributes = record.goalMet
            case .rest: contributes = false
            }
            if contributes {
                current += 1
                longest = max(longest, current)
            } else {
                current = 0
            }
        } else {
            current = 0
        }
        date = dateStringByAdding(days: 1, to: date)
    }

    return longest
}

private func isRepairableMissedDay(
    _ dateString: String,
    today: String,
    lookup: [String: DayRecordSnapshot]
) -> Bool {
    guard isMissedGoalDay(dateString, lookup: lookup) else {
        return false
    }

    let previousDate = dateStringByAdding(days: -1, to: dateString)
    guard recordContributesToStreak(lookup[previousDate]) else {
        return false
    }

    var cursor = dateStringByAdding(days: 1, to: dateString)
    while cursor < today {
        guard recordContributesToStreak(lookup[cursor]) else {
            return false
        }
        cursor = dateStringByAdding(days: 1, to: cursor)
    }

    return true
}

private func isMissedGoalDay(
    _ dateString: String,
    lookup: [String: DayRecordSnapshot]
) -> Bool {
    guard let record = lookup[dateString] else {
        return true
    }

    return record.dayType == .goal && !record.goalMet
}

private func recordContributesToStreak(_ record: DayRecordSnapshot?) -> Bool {
    guard let record else { return false }

    switch record.dayType {
    case .freeze:
        return true
    case .goal:
        return record.goalMet
    case .rest:
        return false
    }
}

/// Add days to a yyyy-MM-dd date string.
public func dateStringByAdding(days: Int, to dateString: String) -> String {
    let parts = dateString.split(separator: "-")
    guard parts.count == 3,
          let year = Int(parts[0]),
          let month = Int(parts[1]),
          let day = Int(parts[2]),
          let date = streakCalendar.date(from: DateComponents(
              timeZone: streakUTC,
              year: year,
              month: month,
              day: day
          )),
          let newDate = streakCalendar.date(byAdding: .day, value: days, to: date)
    else {
        return dateString
    }

    let components = streakCalendar.dateComponents([.year, .month, .day], from: newDate)
    guard let newYear = components.year,
          let newMonth = components.month,
          let newDay = components.day
    else {
        return dateString
    }

    return String(format: "%04d-%02d-%02d", newYear, newMonth, newDay)
}
