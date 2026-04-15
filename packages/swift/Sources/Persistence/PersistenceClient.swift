import Foundation
import SwiftData

/// Thin wrapper around `PersistenceActor` that features use via `@Dependency`.
/// The actor handles all `ModelContext` isolation.
public struct PersistenceClient: Sendable {
    public let actor: PersistenceActor

    public init(actor: PersistenceActor) {
        self.actor = actor
    }

    /// Create a live client backed by a real on-disk `ModelContainer`.
    public static func live(container: ModelContainer) -> Self {
        Self(actor: PersistenceActor(modelContainer: container))
    }

    /// Create a test client backed by an in-memory `ModelContainer`.
    public static func inMemory() throws -> Self {
        let container = try ModelContainerSetup.makeInMemoryContainer()
        return Self(actor: PersistenceActor(modelContainer: container))
    }
}
