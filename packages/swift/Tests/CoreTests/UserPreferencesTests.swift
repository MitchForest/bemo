import Core
import Foundation
import Testing

@Suite("UserPreferences")
struct UserPreferencesTests {
    @Test("Default values are correct")
    func defaults() {
        let prefs = UserPreferences()
        #expect(prefs.dailyXPGoal == 15)
        #expect(prefs.sessionCardLimit == 20)
        #expect(prefs.startingDifficultyLevel == 1)
        #expect(prefs.autoplayAudio == true)
        #expect(prefs.preferHandwriting == true)
        #expect(prefs.hapticsEnabled == true)
        #expect(prefs.soundEffectsEnabled == true)
    }

    @Test("Codable round-trip preserves all fields")
    func codableRoundTrip() throws {
        let original = UserPreferences(
            dailyXPGoal: 50,
            sessionCardLimit: 25,
            startingDifficultyLevel: 2,
            autoplayAudio: false,
            preferHandwriting: false,
            hapticsEnabled: false,
            soundEffectsEnabled: false
        )

        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(UserPreferences.self, from: data)
        #expect(decoded == original)
    }

    @Test("Decoding with missing keys preserves provided values and fills defaults")
    func decodingWithMissingKeys() throws {
        let json = Data(#"{"dailyXPGoal":30,"autoplayAudio":false}"#.utf8)
        let decoded = try JSONDecoder().decode(UserPreferences.self, from: json)

        #expect(decoded.dailyXPGoal == 30)
        #expect(decoded.autoplayAudio == false)
        #expect(decoded.sessionCardLimit == 20)
        #expect(decoded.startingDifficultyLevel == 1)
        #expect(decoded.preferHandwriting == true)
        #expect(decoded.hapticsEnabled == true)
        #expect(decoded.soundEffectsEnabled == true)
    }

    @Test("Equatable works correctly")
    func equatable() {
        let defaultPrefs = UserPreferences()
        var modified = UserPreferences()
        #expect(defaultPrefs == modified)

        modified.dailyXPGoal = 50
        #expect(defaultPrefs != modified)
    }
}
