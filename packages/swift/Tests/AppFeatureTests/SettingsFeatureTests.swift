import AppFeature
import ComposableArchitecture
import Core
import Foundation
import Persistence
import Testing

@Suite("SettingsFeature")
@MainActor
struct SettingsFeatureTests {
    private func makeSeededPersistence() async throws -> PersistenceClient {
        let persistence = try PersistenceClient.inMemory()
        try await persistence.actor.seedIfNeeded()
        return persistence
    }

    @Test("onAppear loads default preferences")
    func onAppearLoadsDefaults() async throws {
        let persistence = try await makeSeededPersistence()

        let store = TestStore(initialState: SettingsFeature.State()) {
            SettingsFeature()
        } withDependencies: {
            $0.persistence = persistence
        }

        await store.send(.onAppear)
        await store.receive(\.preferencesLoaded) {
            $0.isLoading = false
            $0.preferences = UserPreferences()
            $0.persistedPreferences = UserPreferences()
        }
    }

    @Test("Settings save failure rolls back optimistic changes")
    func saveFailureRollsBackChanges() async throws {
        var initialState = SettingsFeature.State()
        initialState.isLoading = false
        initialState.preferences = UserPreferences(dailyXPGoal: 30)
        initialState.persistedPreferences = UserPreferences()
        initialState.pendingSave = initialState.preferences

        let store = TestStore(initialState: initialState) {
            SettingsFeature()
        }

        await store.send(
            .saveFailed(
                UserPreferences(dailyXPGoal: 30),
                "Couldn't save your settings. Try again."
            )
        ) {
            $0.preferences = UserPreferences()
            $0.pendingSave = nil
            $0.errorMessage = "Couldn't save your settings. Try again."
        }
    }

    @Test("Changing daily goal persists immediately")
    func dailyGoalPersists() async throws {
        let persistence = try await makeSeededPersistence()

        var initialState = SettingsFeature.State()
        initialState.isLoading = false
        initialState.preferences = UserPreferences()

        let store = TestStore(initialState: initialState) {
            SettingsFeature()
        } withDependencies: {
            $0.persistence = persistence
        }

        await store.send(.dailyGoalChanged(30)) {
            $0.preferences.dailyXPGoal = 30
            $0.pendingSave = UserPreferences(dailyXPGoal: 30)
        }
        await store.receive(\.saved)
        {
            $0.persistedPreferences = UserPreferences(dailyXPGoal: 30)
            $0.pendingSave = nil
        }

        // Verify persisted
        let prefs = try await persistence.actor.fetchPreferences()
        #expect(prefs.dailyXPGoal == 30)

        // Verify profile sync
        let profile = try await persistence.actor.fetchProfileSnapshot()
        #expect(profile.dailyXPGoal == 30)
    }

    @Test("Toggling haptics persists")
    func hapticsPersists() async throws {
        let persistence = try await makeSeededPersistence()

        var initialState = SettingsFeature.State()
        initialState.isLoading = false
        initialState.preferences = UserPreferences()

        let store = TestStore(initialState: initialState) {
            SettingsFeature()
        } withDependencies: {
            $0.persistence = persistence
        }

        await store.send(.hapticsToggled(false)) {
            $0.preferences.hapticsEnabled = false
            $0.pendingSave = UserPreferences(hapticsEnabled: false)
        }
        await store.receive(\.saved)
        {
            $0.persistedPreferences = UserPreferences(hapticsEnabled: false)
            $0.pendingSave = nil
        }

        let prefs = try await persistence.actor.fetchPreferences()
        #expect(!prefs.hapticsEnabled)
    }

    @Test("Session length persists")
    func sessionLengthPersists() async throws {
        let persistence = try await makeSeededPersistence()

        var initialState = SettingsFeature.State()
        initialState.isLoading = false
        initialState.preferences = UserPreferences()

        let store = TestStore(initialState: initialState) {
            SettingsFeature()
        } withDependencies: {
            $0.persistence = persistence
        }

        await store.send(.sessionLengthChanged(25)) {
            $0.preferences.sessionCardLimit = 25
            $0.pendingSave = UserPreferences(sessionCardLimit: 25)
        }
        await store.receive(\.saved)
        {
            $0.persistedPreferences = UserPreferences(sessionCardLimit: 25)
            $0.pendingSave = nil
        }

        let prefs = try await persistence.actor.fetchPreferences()
        #expect(prefs.sessionCardLimit == 25)
    }

    @Test("All toggles save correctly")
    func allToggles() async throws {
        let persistence = try await makeSeededPersistence()

        var initialState = SettingsFeature.State()
        initialState.isLoading = false
        initialState.preferences = UserPreferences()

        let store = TestStore(initialState: initialState) {
            SettingsFeature()
        } withDependencies: {
            $0.persistence = persistence
        }

        await store.send(.autoplayAudioToggled(false)) {
            $0.preferences.autoplayAudio = false
            $0.pendingSave = UserPreferences(autoplayAudio: false)
        }
        await store.receive(\.saved)
        {
            $0.persistedPreferences = UserPreferences(autoplayAudio: false)
            $0.pendingSave = nil
        }

        await store.send(.preferHandwritingToggled(false)) {
            $0.preferences.preferHandwriting = false
            $0.persistedPreferences.autoplayAudio = false
            $0.pendingSave = UserPreferences(
                autoplayAudio: false,
                preferHandwriting: false
            )
        }
        await store.receive(\.saved)
        {
            $0.persistedPreferences = UserPreferences(
                autoplayAudio: false,
                preferHandwriting: false
            )
            $0.pendingSave = nil
        }

        await store.send(.soundEffectsToggled(false)) {
            $0.preferences.soundEffectsEnabled = false
            $0.pendingSave = UserPreferences(
                autoplayAudio: false,
                preferHandwriting: false,
                soundEffectsEnabled: false
            )
        }
        await store.receive(\.saved)
        {
            $0.persistedPreferences = UserPreferences(
                autoplayAudio: false,
                preferHandwriting: false,
                soundEffectsEnabled: false
            )
            $0.pendingSave = nil
        }

        await store.send(.startingDifficultyChanged(2)) {
            $0.preferences.startingDifficultyLevel = 2
            $0.pendingSave = UserPreferences(
                startingDifficultyLevel: 2,
                autoplayAudio: false,
                preferHandwriting: false,
                soundEffectsEnabled: false
            )
        }
        await store.receive(\.saved)
        {
            $0.persistedPreferences = UserPreferences(
                startingDifficultyLevel: 2,
                autoplayAudio: false,
                preferHandwriting: false,
                soundEffectsEnabled: false
            )
            $0.pendingSave = nil
        }

        let prefs = try await persistence.actor.fetchPreferences()
        #expect(!prefs.autoplayAudio)
        #expect(!prefs.preferHandwriting)
        #expect(!prefs.soundEffectsEnabled)
        #expect(prefs.startingDifficultyLevel == 2)
    }
}
