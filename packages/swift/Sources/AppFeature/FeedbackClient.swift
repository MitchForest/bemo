import ComposableArchitecture
import Foundation

/// Haptic and sound feedback for review events and milestones.
public struct FeedbackClient: Sendable {
    public var playCorrect: @Sendable () async -> Void
    public var playIncorrect: @Sendable () async -> Void
    public var playStreakMilestone: @Sendable () async -> Void
    public var playButtonPress: @Sendable () async -> Void

    public init(
        playCorrect: @escaping @Sendable () async -> Void,
        playIncorrect: @escaping @Sendable () async -> Void,
        playStreakMilestone: @escaping @Sendable () async -> Void,
        playButtonPress: @escaping @Sendable () async -> Void
    ) {
        self.playCorrect = playCorrect
        self.playIncorrect = playIncorrect
        self.playStreakMilestone = playStreakMilestone
        self.playButtonPress = playButtonPress
    }
}

// MARK: - Live Implementation

#if canImport(UIKit)
import UIKit
import AudioToolbox

extension FeedbackClient {
    static let live = FeedbackClient(
        playCorrect: {
            await MainActor.run {
                UINotificationFeedbackGenerator().notificationOccurred(.success)
            }
            AudioServicesPlaySystemSound(1054)
        },
        playIncorrect: {
            await MainActor.run {
                UINotificationFeedbackGenerator().notificationOccurred(.error)
            }
            AudioServicesPlaySystemSound(1053)
        },
        playStreakMilestone: {
            await MainActor.run {
                UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
            }
        },
        playButtonPress: {
            await MainActor.run {
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
            }
        }
    )
}
#endif

// MARK: - TCA Dependency

private enum FeedbackClientKey: DependencyKey {
    static var liveValue: FeedbackClient {
        #if canImport(UIKit)
        return .live
        #else
        FeedbackClient(
            playCorrect: {},
            playIncorrect: {},
            playStreakMilestone: {},
            playButtonPress: {}
        )
        #endif
    }

    static var testValue: FeedbackClient { .noop }
}

extension FeedbackClient {
    static let noop = FeedbackClient(
        playCorrect: {},
        playIncorrect: {},
        playStreakMilestone: {},
        playButtonPress: {}
    )
}

extension DependencyValues {
    public var feedbackClient: FeedbackClient {
        get { self[FeedbackClientKey.self] }
        set { self[FeedbackClientKey.self] = newValue }
    }
}
