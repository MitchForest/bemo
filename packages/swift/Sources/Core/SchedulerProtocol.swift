import Foundation

/// A scheduler computes the next review interval for a card given a rating.
/// FSRS is the primary implementation; the scaffolded scheduler wraps it.
public protocol SchedulerProtocol: Sendable {
    func schedule(cardState: CardState, rating: Rating, now: Date) -> SchedulingOutput
}
