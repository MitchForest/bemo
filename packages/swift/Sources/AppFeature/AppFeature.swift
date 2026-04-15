import ComposableArchitecture
import Core
import Foundation
import Persistence

@Reducer
public struct AppFeature {
    @ObservableState
    public struct State: Equatable {
        public var deckList = DeckListFeature.State()
        public var path = StackState<Path.State>()
        public var isSeeding = true
        public var seedingError: String?

        // Motivation system
        public var dailyProgress: DailyProgress?
        public var weekDays: [DayStatus] = []
        public var showingMilestone: Int?
        public var freezeLimitMessage: String?

        // Streak repair
        public var repairEligibility: RepairEligibility?
        public var showingRepairOffer: Bool = false
        public var activeRepair: RepairEligibility?

        // Toast
        public var toastMessage: String?

        public init(
            deckList: DeckListFeature.State = DeckListFeature.State(),
            path: StackState<Path.State> = StackState(),
            isSeeding: Bool = true,
            seedingError: String? = nil
        ) {
            self.deckList = deckList
            self.path = path
            self.isSeeding = isSeeding
            self.seedingError = seedingError
        }
    }

    public enum Action: Sendable {
        case onAppear
        case seedingComplete
        case seedingFailed(String)
        case deckList(DeckListFeature.Action)
        case path(StackActionOf<Path>)

        // Motivation
        case refreshDailyProgress
        case dailyProgressLoaded(DailyProgress, [DayStatus])
        case dailyProgressRefreshFailed(String)
        case repairEligibilityLoaded(RepairEligibility)
        case repairEligibilityLoadFailed(String)

        // Milestones
        case milestoneDetected(Int)
        case milestoneDismissed

        // Calendar
        case calendarDayTapped(String)
        case freezeToggled(String, DayType)
        case freezeToggleCompleted
        case freezeToggleFailed(String)
        case freezeLimitReached(String)
        case freezeLimitDismissed

        // Streak repair
        case repairOfferTapped
        case repairOfferDismissed
        case repairCompleted
        case repairFailed
        case reviewDismissPersistenceFailed(String)

        // Settings
        case settingsTapped
        case runtimePreferencesFailed(String)

        // Toast
        case toastDismissed
    }

    @Reducer
    public enum Path {
        // periphery:ignore
        case deckDetail(DeckDetailFeature)
        // periphery:ignore
        case entryList(EntryListFeature)
        // periphery:ignore
        case reviewSession(ReviewFeature)
        // periphery:ignore
        case settings(SettingsFeature)
        // periphery:ignore
        case deckStats(StatsFeature)
    }

    @Dependency(\.persistence) var persistence
    @Dependency(\.feedbackClient) var feedbackClient
    @Dependency(\.date) var date

    public init() {}

    public var body: some ReducerOf<Self> {
        Scope(state: \.deckList, action: \.deckList) {
            DeckListFeature()
        }

        Reduce { state, action in
            switch action {
            case .onAppear:
                let actor = persistence.actor
                return .run { send in
                    do {
                        try await actor.seedIfNeeded()
                        await send(.seedingComplete)
                    } catch {
                        await send(.seedingFailed(error.localizedDescription))
                    }
                }

            case .seedingComplete:
                state.isSeeding = false
                state.seedingError = nil
                return .merge(
                    .send(.deckList(.onAppear)),
                    .send(.refreshDailyProgress)
                )

            case let .seedingFailed(message):
                state.isSeeding = false
                state.seedingError = message
                return .none

            case let .deckList(.deckTapped(id)):
                let deck = state.deckList.decks.first { $0.id == id }
                if let deck {
                    state.path.append(
                        .deckDetail(DeckDetailFeature.State(
                            deckID: deck.id,
                            name: deck.name,
                            description: deck.description
                        ))
                    )
                }
                return .none

            case let .path(.element(id: id, action: .deckDetail(.viewEntriesTapped))):
                guard let deckDetail = state.path[id: id, case: \.deckDetail] else {
                    return .none
                }
                state.path.append(
                    .entryList(
                        EntryListFeature.State(
                            deckID: deckDetail.deckID,
                            deckName: deckDetail.name
                        )
                    )
                )
                return .none

            case let .path(.element(id: id, action: .deckDetail(.viewStatsTapped))):
                guard let deckDetail = state.path[id: id, case: \.deckDetail] else {
                    return .none
                }
                state.path.append(
                    .deckStats(
                        StatsFeature.State(
                            deckID: deckDetail.deckID,
                            deckName: deckDetail.name
                        )
                    )
                )
                return .none

            case let .path(.element(id: id, action: .deckDetail(.startReviewTapped))):
                guard let deckDetail = state.path[id: id, case: \.deckDetail] else {
                    return .none
                }
                state.path.append(
                    .reviewSession(
                        ReviewFeature.State(
                            deckID: deckDetail.deckID,
                            deckName: deckDetail.name
                        )
                    )
                )
                return .none

            case let .path(.element(id: id, action: .reviewSession(.dismissTapped))):
                let reviewState = state.path[id: id, case: \.reviewSession]
                let totalXP = reviewState?.totalXP ?? 0
                let totalAnswered = reviewState?.totalAnswered ?? 0
                let sessionComplete = reviewState?.isSessionComplete ?? false
                let activeRepair = state.activeRepair

                _ = state.path.popLast()
                state.activeRepair = nil
                state.showingRepairOffer = false

                let detailID = state.path.ids.last.flatMap { topID in
                    state.path[id: topID, case: \.deckDetail] != nil ? topID : nil
                }
                let actor = persistence.actor
                let dateString = streakDateString(for: date.now)

                return .run { send in
                    if sessionComplete {
                        do {
                            _ = try await actor.accumulateSessionResult(
                                dateString: dateString,
                                xpEarned: totalXP,
                                cardsReviewed: totalAnswered
                            )

                            if let activeRepair,
                               let missedDate = activeRepair.missedDateString,
                               totalXP >= activeRepair.requiredXP {
                                try await actor.repairStreak(missedDateString: missedDate)
                            }
                        } catch {
                            await send(
                                .reviewDismissPersistenceFailed(
                                    "Couldn't save this session's progress. Review results may be incomplete."
                                )
                            )
                        }
                    }

                    if let detailID {
                        await send(.path(.element(id: detailID, action: .deckDetail(.onAppear))))
                    }
                    await send(.refreshDailyProgress)
                }

            // Refresh deck detail when returning from entry list (entries may have changed)
            case .path(.element(id: _, action: .entryList(.deleteCompleted))):
                if let detailID = state.path.ids.dropLast().last,
                   state.path[id: detailID, case: \.deckDetail] != nil {
                    return .send(.path(.element(id: detailID, action: .deckDetail(.onAppear))))
                }
                return .none

            case .path(.element(id: _, action: .entryList(.addEntry(.presented(.saveCompleted))))):
                if let detailID = state.path.ids.dropLast().last,
                   state.path[id: detailID, case: \.deckDetail] != nil {
                    return .send(.path(.element(id: detailID, action: .deckDetail(.onAppear))))
                }
                return .none

            // Refresh deck list when deck edit completes from deck detail
            case .path(.element(id: _, action: .deckDetail(.deckEdit(.presented(.saveCompleted))))):
                return .send(.deckList(.onAppear))

            // Stats — no actions to handle from parent
            case .path(.element(id: _, action: .deckStats)):
                return .none

            // Settings — refresh daily progress when preferences change
            case .path(.element(id: _, action: .settings(.saved))):
                return .send(.refreshDailyProgress)

            case .path(.element(id: _, action: .settings)):
                return .none

            // MARK: - Motivation

            case .refreshDailyProgress:
                let actor = persistence.actor
                let todayString = streakDateString(for: date.now)
                return .run { send in
                    do {
                        let progress = try await actor.fetchDailyProgress(
                            todayDateString: todayString
                        )
                        let week = try await actor.fetchWeekStatuses(
                            centerDate: todayString
                        )
                        await send(.dailyProgressLoaded(progress, week))
                    } catch {
                        await send(
                            .dailyProgressRefreshFailed(
                                "Couldn't refresh today's progress. Pull to retry."
                            )
                        )
                    }
                }

            case let .dailyProgressLoaded(progress, week):
                let previousStreak = state.dailyProgress?.streak.currentStreak ?? 0
                state.dailyProgress = progress
                state.weekDays = week
                state.repairEligibility = nil
                state.showingRepairOffer = false

                // Check for milestone
                let currentStreak = progress.streak.currentStreak
                if currentStreak > previousStreak,
                   let milestone = StreakMilestones.milestone(for: currentStreak) {
                    return .send(.milestoneDetected(milestone))
                }

                // Check repair eligibility if streak is broken
                if !progress.streak.streakIsAlive && !progress.goalMet {
                    let actor = persistence.actor
                    let todayString = progress.todayDateString
                    let goal = progress.dailyGoal
                    return .run { send in
                        do {
                            let eligibility = try await actor.fetchRepairEligibility(
                                todayDateString: todayString,
                                dailyGoal: goal
                            )
                            await send(.repairEligibilityLoaded(eligibility))
                        } catch {
                            await send(
                                .repairEligibilityLoadFailed(
                                    "Couldn't check whether streak repair is available right now."
                                )
                            )
                        }
                    }
                }
                return .none

            case let .dailyProgressRefreshFailed(message):
                state.toastMessage = message
                return .none

            case let .repairEligibilityLoaded(eligibility):
                state.repairEligibility = eligibility
                state.showingRepairOffer = eligibility.missedDateString != nil
                return .none

            case let .repairEligibilityLoadFailed(message):
                state.toastMessage = message
                return .none

            // MARK: - Milestones

            case let .milestoneDetected(count):
                state.showingMilestone = count
                let actor = persistence.actor
                let feedback = feedbackClient
                return .run { send in
                    do {
                        let prefs = try await actor.fetchPreferences()
                        guard prefs.hapticsEnabled else { return }
                        await feedback.playStreakMilestone()
                    } catch {
                        await send(
                            .runtimePreferencesFailed(
                                "Couldn't load settings. Milestone feedback is unavailable."
                            )
                        )
                    }
                }

            case .milestoneDismissed:
                state.showingMilestone = nil
                return .none

            case let .runtimePreferencesFailed(message):
                state.toastMessage = message
                return .none

            // MARK: - Calendar

            case let .calendarDayTapped(dateString):
                let existing = state.weekDays.first { $0.dateString == dateString }
                guard let day = existing,
                      day.isToday || day.isFuture || isWithinGraceWindow(dateString, state: state)
                else {
                    return .none
                }

                // Toggle between goal and freeze
                let newType: DayType = day.dayType == .freeze ? .goal : .freeze
                return .send(.freezeToggled(dateString, newType))

            case let .freezeToggled(dateString, newType):
                let actor = persistence.actor
                return .run { send in
                    do {
                        let result = try await actor.toggleDayType(
                            dateString: dateString,
                            dayType: newType
                        )
                        switch result {
                        case .allowed:
                            await send(.freezeToggleCompleted)
                        case .weeklyLimitReached:
                            await send(
                                .freezeLimitReached(
                                    "You can only set 2 freeze days per week."
                                )
                            )
                        case .monthlyLimitReached:
                            await send(
                                .freezeLimitReached(
                                    "You've reached the monthly freeze limit (10 days)."
                                )
                            )
                        }
                    } catch {
                        await send(
                            .freezeToggleFailed(
                                "Couldn't update that day. Try again."
                            )
                        )
                    }
                }

            case .freezeToggleCompleted:
                return .send(.refreshDailyProgress)

            case let .freezeLimitReached(message):
                state.freezeLimitMessage = message
                return .none

            case let .freezeToggleFailed(message):
                state.toastMessage = message
                return .none

            case .freezeLimitDismissed:
                state.freezeLimitMessage = nil
                return .none

            // MARK: - Streak Repair

            case .repairOfferTapped:
                state.showingRepairOffer = false
                state.activeRepair = state.repairEligibility
                if let deck = state.deckList.decks.first(where: { $0.dueCount > 0 }) ?? state.deckList.decks.first {
                    state.path.append(
                        .reviewSession(
                            ReviewFeature.State(
                                deckID: deck.id,
                                deckName: deck.name
                            )
                        )
                    )
                }
                return .none

            case .repairOfferDismissed:
                state.showingRepairOffer = false
                state.activeRepair = nil
                return .none

            case .repairCompleted:
                guard let missed = state.repairEligibility?.missedDateString else {
                    return .none
                }
                let actor = persistence.actor
                return .run { send in
                    do {
                        try await actor.repairStreak(missedDateString: missed)
                        await send(.refreshDailyProgress)
                    } catch {
                        await send(.repairFailed)
                    }
                }

            case .repairFailed:
                state.toastMessage = "Couldn't repair your streak. Try again later."
                return .none

            case let .reviewDismissPersistenceFailed(message):
                state.toastMessage = message
                return .none

            case .settingsTapped:
                state.path.append(.settings(SettingsFeature.State()))
                return .none

            case .toastDismissed:
                state.toastMessage = nil
                return .none

            case .deckList:
                return .none

            case .path:
                return .none
            }
        }
        .forEach(\.path, action: \.path)
    }
}

extension AppFeature.Path.State: Equatable, Sendable {}
extension AppFeature.Path.Action: Sendable {}

// MARK: - Helpers

/// Check if a date is within the retroactive grace window (today or yesterday).
private func isWithinGraceWindow(_ dateString: String, state: AppFeature.State) -> Bool {
    guard let todayString = state.dailyProgress?.todayDateString else { return false }
    let yesterday = dateStringByAdding(days: -1, to: todayString)
    return dateString == todayString || dateString == yesterday
}
