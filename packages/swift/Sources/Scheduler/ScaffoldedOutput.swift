import Core

/// The result of a scaffolded scheduling decision — FSRS output plus updated scaffolding state.
public struct ScaffoldedOutput: Sendable, Equatable {
    /// The FSRS scheduling result (new card state + interval).
    public var schedulingOutput: SchedulingOutput

    /// The updated scaffolding state (difficulty level + consecutive counters).
    public var scaffoldingState: ScaffoldingState

    public init(schedulingOutput: SchedulingOutput, scaffoldingState: ScaffoldingState) {
        self.schedulingOutput = schedulingOutput
        self.scaffoldingState = scaffoldingState
    }
}
