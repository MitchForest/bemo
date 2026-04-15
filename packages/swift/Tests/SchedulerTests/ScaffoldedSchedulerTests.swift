import Core
import Scheduler
import Testing
import Foundation

@Suite("ScaffoldedScheduler")
struct ScaffoldedSchedulerTests {

    // MARK: - Helpers

    private let sched = ScaffoldedScheduler(wrapping: FSRSScheduler(config: .default))
    private let now = Date(timeIntervalSinceReferenceDate: 0)

    private func newCardState() -> CardState {
        CardState(
            difficulty: 5.0,
            stability: 2.0,
            reps: 1,
            lapses: 0,
            lastReview: nil,
            nextDue: .distantPast,
            phase: .review,
            step: nil
        )
    }

    private func run(
        _ rating: Rating,
        scaffolding: ScaffoldingState,
        wasCorrect: Bool? = nil,
        maxDifficultyLevel: DifficultyLevel = .productiveUse
    ) -> ScaffoldedOutput {
        sched.scheduleWithScaffolding(
            cardState: newCardState(),
            rating: rating,
            wasCorrect: wasCorrect ?? (rating != .again),
            scaffolding: scaffolding,
            maxDifficultyLevel: maxDifficultyLevel,
            now: now
        )
    }

    // MARK: - Promotion tests

    @Test("2 successes at recognition promotes to cuedRecall")
    func promotionRecognitionToCuedRecall() {
        var sc = ScaffoldingState(difficultyLevel: .recognition)

        sc = run(.good, scaffolding: sc).scaffoldingState
        #expect(sc.difficultyLevel == .recognition)
        #expect(sc.consecutiveSuccesses == 1)

        sc = run(.good, scaffolding: sc).scaffoldingState
        #expect(sc.difficultyLevel == .cuedRecall)
        #expect(sc.consecutiveSuccesses == 0)
        #expect(sc.consecutiveFailures == 0)
    }

    @Test("2 successes at cuedRecall promotes to freeRecall")
    func promotionCuedRecallToFreeRecall() {
        let sc = ScaffoldingState(
            difficultyLevel: .cuedRecall, consecutiveSuccesses: 1
        )
        let out = run(.easy, scaffolding: sc)
        #expect(out.scaffoldingState.difficultyLevel == .freeRecall)
    }

    @Test("2 successes at freeRecall promotes to productiveUse")
    func promotionFreeRecallToProductiveUse() {
        let sc = ScaffoldingState(
            difficultyLevel: .freeRecall, consecutiveSuccesses: 1
        )
        let out = run(.good, scaffolding: sc)
        #expect(out.scaffoldingState.difficultyLevel == .productiveUse)
    }

    @Test("2 successes at productiveUse stays at ceiling")
    func promotionCeiling() {
        let sc = ScaffoldingState(
            difficultyLevel: .productiveUse, consecutiveSuccesses: 1
        )
        let out = run(.good, scaffolding: sc)
        #expect(out.scaffoldingState.difficultyLevel == .productiveUse)
        #expect(out.scaffoldingState.consecutiveSuccesses == 2)
    }

    // MARK: - Demotion tests

    @Test("2 failures at productiveUse demotes to freeRecall")
    func demotionProductiveUseToFreeRecall() {
        var sc = ScaffoldingState(difficultyLevel: .productiveUse)

        sc = run(.again, scaffolding: sc).scaffoldingState
        #expect(sc.difficultyLevel == .productiveUse)
        #expect(sc.consecutiveFailures == 1)

        sc = run(.again, scaffolding: sc).scaffoldingState
        #expect(sc.difficultyLevel == .freeRecall)
        #expect(sc.consecutiveFailures == 0)
        #expect(sc.consecutiveSuccesses == 0)
    }

    @Test("2 failures at freeRecall demotes to cuedRecall")
    func demotionFreeRecallToCuedRecall() {
        let sc = ScaffoldingState(
            difficultyLevel: .freeRecall, consecutiveFailures: 1
        )
        let out = run(.again, scaffolding: sc)
        #expect(out.scaffoldingState.difficultyLevel == .cuedRecall)
    }

    @Test("2 failures at cuedRecall demotes to recognition")
    func demotionCuedRecallToRecognition() {
        let sc = ScaffoldingState(
            difficultyLevel: .cuedRecall, consecutiveFailures: 1
        )
        let out = run(.again, scaffolding: sc)
        #expect(out.scaffoldingState.difficultyLevel == .recognition)
    }

    @Test("2 failures at recognition stays at floor")
    func demotionFloor() {
        let sc = ScaffoldingState(
            difficultyLevel: .recognition, consecutiveFailures: 1
        )
        let out = run(.again, scaffolding: sc)
        #expect(out.scaffoldingState.difficultyLevel == .recognition)
        #expect(out.scaffoldingState.consecutiveFailures == 2)
    }

    // MARK: - Mixed results

    @Test("Success then failure resets success counter, no promotion")
    func mixedResultsNoPromotion() {
        var sc = ScaffoldingState(difficultyLevel: .recognition)

        sc = run(.good, scaffolding: sc).scaffoldingState
        #expect(sc.consecutiveSuccesses == 1)
        #expect(sc.consecutiveFailures == 0)

        sc = run(.again, scaffolding: sc).scaffoldingState
        #expect(sc.difficultyLevel == .recognition)
        #expect(sc.consecutiveSuccesses == 0)
        #expect(sc.consecutiveFailures == 1)
    }

    @Test("1 success, 1 failure, then 2 successes promotes")
    func mixedThenPromotes() {
        var sc = ScaffoldingState(difficultyLevel: .recognition)

        sc = run(.good, scaffolding: sc).scaffoldingState
        sc = run(.again, scaffolding: sc).scaffoldingState
        #expect(sc.consecutiveSuccesses == 0)

        sc = run(.good, scaffolding: sc).scaffoldingState
        #expect(sc.consecutiveSuccesses == 1)

        sc = run(.good, scaffolding: sc).scaffoldingState
        #expect(sc.difficultyLevel == .cuedRecall)
    }

    // MARK: - FSRS passthrough

    @Test("FSRS output is passed through unchanged by scaffolding")
    func fsrsPassthrough() {
        let scaffolding = ScaffoldingState(
            difficultyLevel: .freeRecall, consecutiveSuccesses: 1
        )
        let state = newCardState()

        let fsrsOnly = sched.schedule(
            cardState: state, rating: .good, now: now
        )
        let scaffolded = sched.scheduleWithScaffolding(
            cardState: state,
            rating: .good,
            wasCorrect: true,
            scaffolding: scaffolding,
            now: now
        )

        #expect(scaffolded.schedulingOutput == fsrsOnly)
    }

    @Test("SchedulerProtocol conformance delegates to inner scheduler")
    func protocolConformance() {
        let state = newCardState()

        let inner = FSRSScheduler(config: .default)
        let expected = inner.schedule(
            cardState: state, rating: .hard, now: now
        )
        let actual = sched.schedule(
            cardState: state, rating: .hard, now: now
        )

        #expect(actual == expected)
    }

    // MARK: - Hard rating counts as success

    @Test("Hard rating counts as success for scaffolding")
    func hardRatingIsSuccess() {
        let sc = ScaffoldingState(
            difficultyLevel: .recognition, consecutiveSuccesses: 1
        )
        let out = run(.hard, scaffolding: sc)
        #expect(out.scaffoldingState.difficultyLevel == .cuedRecall)
    }

    @Test("Easy rating counts as success for scaffolding")
    func easyRatingIsSuccess() {
        let sc = ScaffoldingState(
            difficultyLevel: .recognition, consecutiveSuccesses: 1
        )
        let out = run(.easy, scaffolding: sc)
        #expect(out.scaffoldingState.difficultyLevel == .cuedRecall)
    }

    @Test("Incorrect partial-credit review counts as scaffolding failure")
    func incorrectPartialCreditCountsAsFailure() {
        let sc = ScaffoldingState(
            difficultyLevel: .cuedRecall,
            consecutiveSuccesses: 1
        )
        let out = run(.hard, scaffolding: sc, wasCorrect: false)
        #expect(out.scaffoldingState.difficultyLevel == .cuedRecall)
        #expect(out.scaffoldingState.consecutiveSuccesses == 0)
        #expect(out.scaffoldingState.consecutiveFailures == 1)
    }

    @Test("Invalid persisted level is clamped to template ceiling before transition")
    func invalidPersistedLevelClampsToTemplateCeiling() {
        let sc = ScaffoldingState(
            difficultyLevel: .productiveUse,
            consecutiveSuccesses: 1
        )
        let out = run(
            .good,
            scaffolding: sc,
            wasCorrect: true,
            maxDifficultyLevel: .freeRecall
        )
        #expect(out.scaffoldingState.difficultyLevel == .freeRecall)
        #expect(out.scaffoldingState.consecutiveSuccesses == 1)
        #expect(out.scaffoldingState.consecutiveFailures == 0)
    }
}
