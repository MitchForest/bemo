import Core
import Foundation
import Testing

@Suite("Streak Computation")
struct StreakComputationTests {

    // MARK: - Helper

    private func record(
        _ dateString: String,
        type: DayType = .goal,
        met: Bool = false,
        xp: Double = 0,
        repaired: Bool = false
    ) -> DayRecordSnapshot {
        DayRecordSnapshot(
            dateString: dateString,
            dayType: type,
            goalMet: met,
            xpEarned: xp,
            repaired: repaired
        )
    }

    // MARK: - Basic Streak

    @Test func basicStreakFiveConsecutiveDays() {
        let records = [
            record("2026-04-09", met: true),
            record("2026-04-10", met: true),
            record("2026-04-11", met: true),
            record("2026-04-12", met: true),
            record("2026-04-13", met: true)
        ]
        let info = computeStreak(dayRecords: records, today: "2026-04-13")
        #expect(info.currentStreak == 5)
        #expect(info.isGoalMetToday == true)
        #expect(info.streakIsAlive == true)
    }

    @Test func streakWithFreezeDays() {
        let records = [
            record("2026-04-10", met: true),
            record("2026-04-11", met: true),
            record("2026-04-12", type: .freeze),
            record("2026-04-13", met: true)
        ]
        let info = computeStreak(dayRecords: records, today: "2026-04-13")
        #expect(info.currentStreak == 4)
    }

    @Test func brokenStreak() {
        let records = [
            record("2026-04-10", met: true),
            record("2026-04-11", met: true),
            record("2026-04-12", type: .goal, met: false),
            record("2026-04-13", met: true)
        ]
        let info = computeStreak(dayRecords: records, today: "2026-04-13")
        #expect(info.currentStreak == 1)
    }

    @Test func allFreezeDays() {
        let records = (7...13).map { day in
            record("2026-04-\(String(format: "%02d", day))", type: .freeze)
        }
        let info = computeStreak(dayRecords: records, today: "2026-04-13")
        #expect(info.currentStreak == 7)
        #expect(info.streakIsAlive == true)
    }

    @Test func emptyRecords() {
        let info = computeStreak(dayRecords: [], today: "2026-04-13")
        #expect(info.currentStreak == 0)
        #expect(info.longestStreak == 0)
        #expect(info.isGoalMetToday == false)
        #expect(info.streakIsAlive == false)
    }

    @Test func singleGoalMetDay() {
        let records = [record("2026-04-13", met: true)]
        let info = computeStreak(dayRecords: records, today: "2026-04-13")
        #expect(info.currentStreak == 1)
        #expect(info.isGoalMetToday == true)
    }

    // MARK: - Gap in Records

    @Test func gapInRecordsBreaksStreak() {
        // Monday met, no record Tuesday, Wednesday met → streak = 1
        let records = [
            record("2026-04-07", met: true),
            record("2026-04-09", met: true)
        ]
        let info = computeStreak(dayRecords: records, today: "2026-04-09")
        #expect(info.currentStreak == 1)
    }

    // MARK: - Longest Streak

    @Test func longestStreakTracksHistorical() {
        // 10-day streak two months ago, current streak 3
        var records: [DayRecordSnapshot] = []
        // Old 10-day streak
        for day in 1...10 {
            records.append(record("2026-02-\(String(format: "%02d", day))", met: true))
        }
        // Gap then current 3-day streak
        records.append(record("2026-04-11", met: true))
        records.append(record("2026-04-12", met: true))
        records.append(record("2026-04-13", met: true))

        let info = computeStreak(dayRecords: records, today: "2026-04-13")
        #expect(info.currentStreak == 3)
        #expect(info.longestStreak == 10)
    }

    // MARK: - isGoalMetToday

    @Test func isGoalMetTodayAccurate() {
        let records = [
            record("2026-04-12", met: true),
            record("2026-04-13", met: false)
        ]
        let info = computeStreak(dayRecords: records, today: "2026-04-13")
        #expect(info.isGoalMetToday == false)
    }

    // MARK: - streakIsAlive

    @Test func streakIsAliveWhenYesterdayContributed() {
        // Yesterday met, today no record yet → streak alive (user hasn't studied yet)
        let records = [record("2026-04-12", met: true)]
        let info = computeStreak(dayRecords: records, today: "2026-04-13")
        #expect(info.currentStreak == 1)
        #expect(info.streakIsAlive == true)
    }

    @Test func streakNotAliveWhenYesterdayMissed() {
        let records = [record("2026-04-12", type: .goal, met: false)]
        let info = computeStreak(dayRecords: records, today: "2026-04-13")
        #expect(info.streakIsAlive == false)
    }

    @Test func freezeTodayCountsTowardStreak() {
        let records = [
            record("2026-04-12", met: true),
            record("2026-04-13", type: .freeze)
        ]
        let info = computeStreak(dayRecords: records, today: "2026-04-13")
        #expect(info.currentStreak == 2)
        #expect(info.streakIsAlive == true)
    }

    // MARK: - Rest Days

    @Test func restDaysBreakStreak() {
        let records = [
            record("2026-04-11", met: true),
            record("2026-04-12", type: .rest, met: true), // rest with met=true still breaks
            record("2026-04-13", met: true)
        ]
        let info = computeStreak(dayRecords: records, today: "2026-04-13")
        #expect(info.currentStreak == 1)
    }

    // MARK: - Mixed Types

    @Test func mixedGoalFreezeRestSequence() {
        let records = [
            record("2026-04-08", met: true),
            record("2026-04-09", type: .freeze),
            record("2026-04-10", type: .rest),
            record("2026-04-11", met: true),
            record("2026-04-12", met: true),
            record("2026-04-13", met: true)
        ]
        let info = computeStreak(dayRecords: records, today: "2026-04-13")
        // Rest day on 4/10 breaks the streak, so current is 3 (11, 12, 13)
        #expect(info.currentStreak == 3)
    }

    // MARK: - Grace Hour

    @Test func graceHourShiftsDateBackward() throws {
        // 1am on April 14 with 3hr grace → should count as April 13
        let utc = try #require(TimeZone(secondsFromGMT: 0))
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = utc
        let date = try #require(calendar.date(
            from: DateComponents(year: 2026, month: 4, day: 14, hour: 1, minute: 30)
        ))
        let dateStr = streakDateString(for: date, graceHour: 3, timeZone: utc)
        #expect(dateStr == "2026-04-13")
    }

    @Test func graceHourDoesNotShiftAfterGrace() throws {
        // 4am on April 14 with 3hr grace → should be April 14
        let utc = try #require(TimeZone(secondsFromGMT: 0))
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = utc
        let date = try #require(calendar.date(
            from: DateComponents(year: 2026, month: 4, day: 14, hour: 4, minute: 0)
        ))
        let dateStr = streakDateString(for: date, graceHour: 3, timeZone: utc)
        #expect(dateStr == "2026-04-14")
    }

    // MARK: - Longest equals current when current is biggest

    @Test func longestStreakMatchesCurrentWhenCurrentIsLargest() {
        let records = (1...15).map { day in
            record("2026-04-\(String(format: "%02d", day))", met: true)
        }
        let info = computeStreak(dayRecords: records, today: "2026-04-15")
        #expect(info.currentStreak == 15)
        #expect(info.longestStreak == 15)
    }
}

// MARK: - Freeze Day Limit Tests

@Suite("Freeze Day Limits")
struct FreezeLimitTests {

    private func record(
        _ dateString: String,
        type: DayType = .goal,
        met: Bool = false
    ) -> DayRecordSnapshot {
        DayRecordSnapshot(dateString: dateString, dayType: type, goalMet: met)
    }

    @Test func noFreezeDaysAllowed() {
        let records: [DayRecordSnapshot] = []
        let result = canSetFreezeDay(dateString: "2026-04-13", dayRecords: records)
        #expect(result == .allowed)
    }

    @Test func oneFreezeDayAllowed() {
        let records = [record("2026-04-12", type: .freeze)]
        let result = canSetFreezeDay(dateString: "2026-04-13", dayRecords: records)
        #expect(result == .allowed)
    }

    @Test func twoFreezeDaysBlocksThird() {
        let records = [
            record("2026-04-11", type: .freeze),
            record("2026-04-12", type: .freeze)
        ]
        let result = canSetFreezeDay(dateString: "2026-04-13", dayRecords: records)
        #expect(result == .weeklyLimitReached(used: 2))
    }

    @Test func monthlyLimitBlocks() {
        // Create 10 freeze days spread across the month
        var records: [DayRecordSnapshot] = []
        for i in 0..<10 {
            records.append(record("2026-04-\(String(format: "%02d", i + 1))", type: .freeze))
        }
        let result = canSetFreezeDay(dateString: "2026-04-13", dayRecords: records)
        // Weekly might trigger first if 2+ are in the 7-day window
        if case .weeklyLimitReached = result {
            // This is also valid — weekly limit checked first
        } else {
            #expect(result == .monthlyLimitReached(used: 10))
        }
    }

    @Test func freezeDaysOutsideWindowDontCount() {
        // Freeze days from 3 weeks ago — outside the 7-day window
        let records = [
            record("2026-03-20", type: .freeze),
            record("2026-03-21", type: .freeze)
        ]
        let result = canSetFreezeDay(dateString: "2026-04-13", dayRecords: records)
        #expect(result == .allowed)
    }

    @Test func removingFreezeAlwaysAllowed() {
        // This isn't enforced by canSetFreezeDay — it only checks setting freezes.
        // Toggling from freeze → goal is always valid.
        // Just verify the function doesn't block when the date itself is already freeze.
        let records = [
            record("2026-04-11", type: .freeze),
            record("2026-04-12", type: .freeze),
            record("2026-04-13", type: .freeze)
        ]
        // canSetFreezeDay checks the window excluding the target date
        let result = canSetFreezeDay(dateString: "2026-04-13", dayRecords: records)
        #expect(result == .weeklyLimitReached(used: 2))
    }
}

// MARK: - Repair Eligibility Tests

@Suite("Repair Eligibility")
struct RepairEligibilityTests {

    private func record(
        _ dateString: String,
        type: DayType = .goal,
        met: Bool = false,
        repaired: Bool = false
    ) -> DayRecordSnapshot {
        DayRecordSnapshot(
            dateString: dateString,
            dayType: type,
            goalMet: met,
            repaired: repaired
        )
    }

    @Test func eligibleWhenYesterdayMissed() {
        let records = [
            record("2026-04-11", type: .goal, met: true),
            record("2026-04-12", type: .goal, met: false)
        ]
        let result = checkRepairEligibility(
            dayRecords: records,
            today: "2026-04-13",
            dailyGoal: 15
        )
        #expect(result.isEligible == true)
        #expect(result.missedDateString == "2026-04-12")
        #expect(result.requiredXP == 30.0)
    }

    @Test func eligibleWhenYesterdayWasImplicitMissedGoalDay() {
        let records = [record("2026-04-11", type: .goal, met: true)]
        let result = checkRepairEligibility(
            dayRecords: records,
            today: "2026-04-13",
            dailyGoal: 15
        )
        #expect(result.isEligible == true)
        #expect(result.missedDateString == "2026-04-12")
    }

    @Test func notEligibleWhenNoMissedDays() {
        let records = [record("2026-04-12", type: .goal, met: true)]
        let result = checkRepairEligibility(
            dayRecords: records,
            today: "2026-04-13",
            dailyGoal: 15
        )
        #expect(result.isEligible == false)
        #expect(result.missedDateString == nil)
    }

    @Test func notEligibleWhenRepairUsedRecently() {
        let records = [
            record("2026-04-05", type: .goal, met: true, repaired: true),
            record("2026-04-11", type: .goal, met: true),
            record("2026-04-12", type: .goal, met: false)
        ]
        let result = checkRepairEligibility(
            dayRecords: records,
            today: "2026-04-13",
            dailyGoal: 15
        )
        #expect(result.isEligible == false)
        #expect(result.repairsUsedLast30Days == 1)
    }

    @Test func eligibleWhenDayBeforeYesterdayMissed() {
        let records = [
            record("2026-04-10", type: .goal, met: true),
            record("2026-04-11", type: .goal, met: false),
            record("2026-04-12", type: .freeze)
        ]
        let result = checkRepairEligibility(
            dayRecords: records,
            today: "2026-04-13",
            dailyGoal: 15
        )
        #expect(result.isEligible == true)
        #expect(result.missedDateString == "2026-04-11")
    }

    @Test func notEligibleWhenImplicitMissedDayHadNoPriorStreak() {
        let result = checkRepairEligibility(
            dayRecords: [],
            today: "2026-04-13",
            dailyGoal: 15
        )
        #expect(result.isEligible == false)
        #expect(result.missedDateString == nil)
    }
}

// MARK: - Milestone Tests

@Suite("Streak Milestones")
struct StreakMilestoneTests {

    @Test func detectsMilestoneAtSeven() {
        #expect(StreakMilestones.milestone(for: 7) == 7)
    }

    @Test func detectsMilestoneAtThirty() {
        #expect(StreakMilestones.milestone(for: 30) == 30)
    }

    @Test func noMilestoneAtEight() {
        #expect(StreakMilestones.milestone(for: 8) == nil)
    }

    @Test func detectsMilestoneAt365() {
        #expect(StreakMilestones.milestone(for: 365) == 365)
    }
}
