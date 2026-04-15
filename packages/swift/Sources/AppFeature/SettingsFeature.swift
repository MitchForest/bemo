import ComposableArchitecture
import Core
import Persistence

@Reducer
public struct SettingsFeature {
    @ObservableState
    public struct State: Equatable, Sendable {
        public var preferences: UserPreferences = .init()
        public var persistedPreferences: UserPreferences = .init()
        public var pendingSave: UserPreferences?
        public var isLoading = true
        public var errorMessage: String?

        public init() {}
    }

    public enum Action: Sendable, Equatable {
        case onAppear
        case preferencesLoaded(UserPreferences)
        case preferencesLoadFailed(String)

        case dailyGoalChanged(Int)
        case sessionLengthChanged(Int)
        case startingDifficultyChanged(Int)
        case autoplayAudioToggled(Bool)
        case preferHandwritingToggled(Bool)
        case hapticsToggled(Bool)
        case soundEffectsToggled(Bool)

        case saved(UserPreferences)
        case saveFailed(UserPreferences, String)

        case dismissTapped
    }

    @Dependency(\.persistence) var persistence

    public init() {}

    public var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case .onAppear:
                let actor = persistence.actor
                return .run { send in
                    do {
                        let prefs = try await actor.fetchPreferences()
                        await send(.preferencesLoaded(prefs))
                    } catch {
                        await send(
                            .preferencesLoadFailed(
                                "Couldn't load saved settings. Using defaults for now."
                            )
                        )
                    }
                }

            case let .preferencesLoaded(prefs):
                state.preferences = prefs
                state.persistedPreferences = prefs
                state.pendingSave = nil
                state.isLoading = false
                state.errorMessage = nil
                return .none

            case let .preferencesLoadFailed(message):
                state.preferences = UserPreferences()
                state.persistedPreferences = UserPreferences()
                state.pendingSave = nil
                state.isLoading = false
                state.errorMessage = message
                return .none

            case let .dailyGoalChanged(value):
                state.preferences.dailyXPGoal = value
                state.errorMessage = nil
                state.pendingSave = state.preferences
                return savePreferences(state.preferences)

            case let .sessionLengthChanged(value):
                state.preferences.sessionCardLimit = value
                state.errorMessage = nil
                state.pendingSave = state.preferences
                return savePreferences(state.preferences)

            case let .startingDifficultyChanged(value):
                state.preferences.startingDifficultyLevel = value
                state.errorMessage = nil
                state.pendingSave = state.preferences
                return savePreferences(state.preferences)

            case let .autoplayAudioToggled(value):
                state.preferences.autoplayAudio = value
                state.errorMessage = nil
                state.pendingSave = state.preferences
                return savePreferences(state.preferences)

            case let .preferHandwritingToggled(value):
                state.preferences.preferHandwriting = value
                state.errorMessage = nil
                state.pendingSave = state.preferences
                return savePreferences(state.preferences)

            case let .hapticsToggled(value):
                state.preferences.hapticsEnabled = value
                state.errorMessage = nil
                state.pendingSave = state.preferences
                return savePreferences(state.preferences)

            case let .soundEffectsToggled(value):
                state.preferences.soundEffectsEnabled = value
                state.errorMessage = nil
                state.pendingSave = state.preferences
                return savePreferences(state.preferences)

            case let .saved(savedPreferences):
                guard state.pendingSave == savedPreferences else {
                    return .none
                }
                state.persistedPreferences = savedPreferences
                state.pendingSave = nil
                state.errorMessage = nil
                return .none

            case let .saveFailed(failedPreferences, message):
                guard state.pendingSave == failedPreferences else {
                    return .none
                }
                state.preferences = state.persistedPreferences
                state.pendingSave = nil
                state.errorMessage = message
                return .none

            case .dismissTapped:
                return .none
            }
        }
    }

    private func savePreferences(_ prefs: UserPreferences) -> Effect<Action> {
        let actor = persistence.actor
        return .run { send in
            do {
                try await actor.updatePreferences(prefs)
                await send(.saved(prefs))
            } catch {
                await send(.saveFailed(prefs, "Couldn't save your settings. Try again."))
            }
        }
    }
}
