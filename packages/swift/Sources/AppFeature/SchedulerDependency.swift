import ComposableArchitecture
import Core
import Foundation
import Scheduler

// MARK: - TCA Dependency

private enum SchedulerKey: DependencyKey {
    static let liveValue = ScaffoldedScheduler(
        wrapping: FSRSScheduler(config: .default)
    )
    static let testValue = ScaffoldedScheduler(
        wrapping: FSRSScheduler(config: .default)
    )
}

extension DependencyValues {
    public var scheduler: ScaffoldedScheduler {
        get { self[SchedulerKey.self] }
        set { self[SchedulerKey.self] = newValue }
    }
}
