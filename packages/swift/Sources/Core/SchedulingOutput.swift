/// The result of a scheduling decision — new card state after a review.
public struct SchedulingOutput: Sendable, Equatable {
    /// The updated card state.
    public var cardState: CardState

    public init(cardState: CardState) {
        self.cardState = cardState
    }
}
