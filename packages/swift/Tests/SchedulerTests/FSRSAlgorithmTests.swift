import Core
import Scheduler
import Testing
import Foundation

/// Test vectors ported from py-fsrs reference implementation (MIT license).
/// All tests use default parameters with fuzzing disabled.
@Suite("FSRS Algorithm")
struct FSRSAlgorithmTests {
    let params = FSRSParameters.default

    // MARK: - Initial stability

    @Test("Initial stability maps to w0–w3 for each rating")
    func initialStabilityPerRating() {
        let expected: [(Rating, Double)] = [
            (.again, 0.212),
            (.hard, 1.2931),
            (.good, 2.3065),
            (.easy, 8.2956)
        ]
        for (rating, expectedValue) in expected {
            let initialStability = FSRSAlgorithm.initialStability(rating: rating, params: params)
            #expect(
                abs(initialStability - expectedValue) < 1e-4,
                "rating \(rating): expected \(expectedValue), got \(initialStability)"
            )
        }
    }

    // MARK: - Initial difficulty

    @Test("Initial difficulty for each rating")
    func initialDifficultyPerRating() {
        // D0 = w4 - e^(w5 * (rating-1)) + 1
        let againDifficulty = FSRSAlgorithm.initialDifficulty(rating: .again, params: params)
        let hardDifficulty = FSRSAlgorithm.initialDifficulty(rating: .hard, params: params)
        let goodDifficulty = FSRSAlgorithm.initialDifficulty(rating: .good, params: params)
        let easyDifficulty = FSRSAlgorithm.initialDifficulty(rating: .easy, params: params)

        // Again has highest difficulty, Easy has lowest
        #expect(againDifficulty > hardDifficulty)
        #expect(hardDifficulty > goodDifficulty)
        #expect(goodDifficulty > easyDifficulty)

        // Verify Again: w4 - e^(w5*0) + 1 = 6.4133 - 1 + 1 = 6.4133
        #expect(abs(againDifficulty - 6.4133) < 1e-4)

        // All values must be in [1, 10]
        #expect(againDifficulty >= 1.0 && againDifficulty <= 10.0)
        #expect(easyDifficulty >= 1.0 && easyDifficulty <= 10.0)
    }

    // MARK: - Next difficulty

    @Test("Next difficulty uses mean reversion toward D0(Easy)")
    func nextDifficultyMeanReversion() {
        let difficulty = 5.0
        let next = FSRSAlgorithm.nextDifficulty(current: difficulty, rating: .good, params: params)
        // Good (rating 3) means delta = 0, so difficulty should stay near current
        #expect(abs(next - difficulty) < 0.5)
    }

    @Test("Next difficulty clamped to [1, 10]")
    func nextDifficultyClamping() {
        // Extreme low difficulty + Easy rating shouldn't go below 1
        let low = FSRSAlgorithm.nextDifficulty(current: 1.0, rating: .easy, params: params)
        #expect(low >= 1.0)

        // Extreme high difficulty + Again rating shouldn't go above 10
        let high = FSRSAlgorithm.nextDifficulty(current: 10.0, rating: .again, params: params)
        #expect(high <= 10.0)
    }

    @Test("Repeated Easy drives difficulty to floor")
    func repeatedEasyDifficultyFloor() {
        var difficulty = FSRSAlgorithm.initialDifficulty(rating: .easy, params: params)
        for _ in 0..<10 {
            difficulty = FSRSAlgorithm.nextDifficulty(current: difficulty, rating: .easy, params: params)
        }
        #expect(difficulty == 1.0, "10 Easy reviews should drive difficulty to 1.0")
    }

    // MARK: - Retrievability

    @Test("Retrievability at elapsed=0 is ~1.0")
    func retrievabilityAtZero() {
        let retrievability = FSRSAlgorithm.retrievability(elapsedDays: 0, stability: 10.0, params: params)
        #expect(abs(retrievability - 1.0) < 1e-6)
    }

    @Test("Retrievability decays over time")
    func retrievabilityDecay() {
        let stability = 10.0
        let oneDayRetrievability = FSRSAlgorithm.retrievability(
            elapsedDays: 1,
            stability: stability,
            params: params
        )
        let tenDayRetrievability = FSRSAlgorithm.retrievability(
            elapsedDays: 10,
            stability: stability,
            params: params
        )
        let thirtyDayRetrievability = FSRSAlgorithm.retrievability(
            elapsedDays: 30,
            stability: stability,
            params: params
        )
        let ninetyDayRetrievability = FSRSAlgorithm.retrievability(
            elapsedDays: 90,
            stability: stability,
            params: params
        )

        #expect(oneDayRetrievability > tenDayRetrievability)
        #expect(tenDayRetrievability > thirtyDayRetrievability)
        #expect(thirtyDayRetrievability > ninetyDayRetrievability)
        #expect(ninetyDayRetrievability > 0)
        #expect(oneDayRetrievability < 1.0)
    }

    @Test("Retrievability at stability days equals desired retention")
    func retrievabilityAtStability() {
        // By definition, at elapsed == stability, R should be approximately desiredRetention
        // Actually, the formula gives R = (1 + factor * S/S)^decay = (1+factor)^decay = 0.9^1 = 0.9
        let stability = 10.0
        let retrievability = FSRSAlgorithm.retrievability(elapsedDays: stability, stability: stability, params: params)
        // (1 + factor)^decay = 0.9 (by construction of factor)
        #expect(abs(retrievability - 0.9) < 1e-6)
    }

    // MARK: - Next interval

    @Test("Next interval from stability")
    func nextIntervalFromStability() {
        // With desiredRetention = 0.9, at S days the retention is 0.9, so interval should ≈ S
        let interval = FSRSAlgorithm.nextInterval(stability: 10.0, params: params)
        #expect(interval == 10, "Interval should be ~10 days for stability 10")
    }

    @Test("Next interval clamped to at least 1 day")
    func nextIntervalMinimum() {
        let interval = FSRSAlgorithm.nextInterval(stability: 0.001, params: params)
        #expect(interval >= 1)
    }

    @Test("Next interval clamped to maximum")
    func nextIntervalMaximum() {
        let interval = FSRSAlgorithm.nextInterval(stability: 1_000_000, params: params)
        #expect(interval <= params.maximumInterval)
    }

    // MARK: - Short-term stability

    @Test("Short-term stability for Good/Easy never decreases")
    func shortTermStabilityFloor() {
        let stability = 5.0
        let goodStability = FSRSAlgorithm.shortTermStability(stability: stability, rating: .good, params: params)
        let easyStability = FSRSAlgorithm.shortTermStability(stability: stability, rating: .easy, params: params)
        #expect(goodStability >= stability)
        #expect(easyStability >= stability)
    }

    @Test("Short-term stability for Again can decrease")
    func shortTermStabilityAgainDecreases() {
        let stability = 5.0
        let againStability = FSRSAlgorithm.shortTermStability(stability: stability, rating: .again, params: params)
        #expect(againStability < stability)
    }

    // MARK: - Recall stability

    @Test("Recall stability increases for Good/Easy")
    func recallStabilityGrowth() {
        let difficulty = 5.0
        let stability = 10.0
        let retrievability = 0.9
        let sGood = FSRSAlgorithm.nextRecallStability(
            difficulty: difficulty, stability: stability, retrievability: retrievability,
            rating: .good, params: params
        )
        let sEasy = FSRSAlgorithm.nextRecallStability(
            difficulty: difficulty, stability: stability, retrievability: retrievability,
            rating: .easy, params: params
        )
        #expect(sGood > stability)
        #expect(sEasy > sGood, "Easy bonus should give higher stability than Good")
    }

    @Test("Hard penalty reduces stability growth")
    func recallStabilityHardPenalty() {
        let difficulty = 5.0
        let stability = 10.0
        let retrievability = 0.9
        let sHard = FSRSAlgorithm.nextRecallStability(
            difficulty: difficulty, stability: stability, retrievability: retrievability,
            rating: .hard, params: params
        )
        let sGood = FSRSAlgorithm.nextRecallStability(
            difficulty: difficulty, stability: stability, retrievability: retrievability,
            rating: .good, params: params
        )
        #expect(sHard < sGood)
        #expect(sHard > stability, "Hard should still increase stability on recall")
    }

    // MARK: - Forget stability

    @Test("Forget stability is less than current stability")
    func forgetStabilityDecreases() {
        let difficulty = 5.0
        let stability = 10.0
        let retrievability = 0.9
        let sForget = FSRSAlgorithm.nextForgetStability(
            difficulty: difficulty, stability: stability, retrievability: retrievability,
            params: params
        )
        #expect(sForget < stability)
        #expect(sForget > 0)
    }

    // MARK: - Full scheduler integration tests

    @Test("Review sequence interval history matches py-fsrs test_review_card")
    func reviewSequenceIntervalHistory() {
        let scheduler = FSRSScheduler()
        var state = CardState()
        var reviewDate = makeDate(2022, 11, 29, 12, 30)

        let ratings: [Rating] = [
            .good, .good, .good, .good, .good, .good,
            .again, .again,
            .good, .good, .good, .good, .good
        ]
        let expectedIntervals = [0, 2, 11, 46, 163, 498, 0, 0, 2, 4, 7, 12, 21]

        var utcCalendar = Calendar(identifier: .gregorian)
        // swiftlint:disable:next force_unwrapping
        utcCalendar.timeZone = TimeZone(identifier: "UTC")!

        var actualIntervals: [Int] = []

        for rating in ratings {
            let output = scheduler.schedule(cardState: state, rating: rating, now: reviewDate)
            state = output.cardState
            let ivlDays = utcCalendar.dateComponents([.day], from: reviewDate, to: state.nextDue).day ?? 0
            actualIntervals.append(ivlDays)
            reviewDate = state.nextDue
        }

        #expect(actualIntervals == expectedIntervals,
                "Expected \(expectedIntervals), got \(actualIntervals)")
    }

    @Test("Stability and difficulty after mixed sequence matches py-fsrs test_memo_state")
    func memoStateAfterSequence() {
        let scheduler = FSRSScheduler(config: .default)
        var state = CardState()

        let ratings: [Rating] = [.again, .good, .good, .good, .good, .good]
        let ivlGaps = [0, 0, 1, 3, 8, 21]

        var reviewDate = makeDate(2022, 11, 29, 12, 30)

        for (rating, gap) in zip(ratings, ivlGaps) {
            reviewDate = reviewDate.addingTimeInterval(Double(gap) * 86400.0)
            let output = scheduler.schedule(cardState: state, rating: rating, now: reviewDate)
            state = output.cardState
        }

        #expect(abs(state.stability - 53.6269) < 1e-4,
                "Expected stability ~53.6269, got \(state.stability)")
        #expect(abs(state.difficulty - 6.3575) < 1e-4,
                "Expected difficulty ~6.3575, got \(state.difficulty)")
    }

    @Test("Repeated Easy drives difficulty to 1.0 via scheduler")
    func repeatedEasyViaScheduler() {
        let scheduler = FSRSScheduler(config: .default)
        var state = CardState()
        // Use same-moment reviews (microsecond offsets) to trigger short-term path
        var reviewDate = makeDate(2022, 11, 29, 12, 30)

        for i in 0..<10 {
            reviewDate = reviewDate.addingTimeInterval(Double(i))
            let output = scheduler.schedule(cardState: state, rating: .easy, now: reviewDate)
            state = output.cardState
        }

        #expect(state.difficulty == 1.0, "Expected difficulty 1.0, got \(state.difficulty)")
    }

    @Test("Learning step progression: Good advances step, graduates on last step")
    func learningStepProgression() {
        let scheduler = FSRSScheduler(config: .init(learningSteps: [60, 600]))
        var state = CardState()
        let now = makeDate(2022, 11, 29, 12, 30)

        // First Good: initialize + advance to step 1
        let out1 = scheduler.schedule(cardState: state, rating: .good, now: now)
        state = out1.cardState
        #expect(state.phase == .learning)
        #expect(state.step == 1)

        // Second Good at step 1 (last step): graduate to Review
        let out2 = scheduler.schedule(cardState: state, rating: .good, now: state.nextDue)
        state = out2.cardState
        #expect(state.phase == .review)
        #expect(state.step == nil)
    }

    @Test("Again in Review enters Relearning")
    func againInReviewEntersRelearning() {
        let scheduler = FSRSScheduler(config: .default)
        var state = CardState()
        let now = makeDate(2022, 11, 29, 12, 30)

        // Graduate to Review first
        var output = scheduler.schedule(cardState: state, rating: .good, now: now)
        state = output.cardState
        output = scheduler.schedule(cardState: state, rating: .good, now: state.nextDue)
        state = output.cardState
        #expect(state.phase == .review)

        // Now rate Again → should enter Relearning
        output = scheduler.schedule(cardState: state, rating: .again, now: state.nextDue)
        state = output.cardState
        #expect(state.phase == .relearning)
        #expect(state.step == 0)
    }

    @Test("Easy from Learning immediately graduates")
    func easyFromLearningGraduates() {
        let scheduler = FSRSScheduler(config: .init(learningSteps: [60, 600]))
        var state = CardState()
        let now = makeDate(2022, 11, 29, 12, 30)

        let output = scheduler.schedule(cardState: state, rating: .easy, now: now)
        state = output.cardState
        #expect(state.phase == .review)
        #expect(state.step == nil)
    }

    @Test("Again resets learning step to 0")
    func againResetsLearningStep() {
        let scheduler = FSRSScheduler(config: .init(learningSteps: [60, 600]))
        var state = CardState()
        let now = makeDate(2022, 11, 29, 12, 30)

        // Advance to step 1
        let out1 = scheduler.schedule(cardState: state, rating: .good, now: now)
        state = out1.cardState
        #expect(state.step == 1)

        // Again resets to step 0
        let out2 = scheduler.schedule(cardState: state, rating: .again, now: state.nextDue)
        state = out2.cardState
        #expect(state.step == 0)
    }

    // MARK: - Helpers

    private func makeDate(_ year: Int, _ month: Int, _ day: Int, _ hour: Int, _ minute: Int) -> Date {
        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = day
        components.hour = hour
        components.minute = minute
        components.second = 0
        components.timeZone = TimeZone(identifier: "UTC")
        // swiftlint:disable:next force_unwrapping
        return Calendar.current.date(from: components)!
    }
}
