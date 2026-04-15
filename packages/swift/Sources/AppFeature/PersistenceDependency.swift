import ComposableArchitecture
import Persistence

extension PersistenceClient: DependencyKey {
    public static let liveValue: PersistenceClient = {
        do {
            return .live(container: try ModelContainerSetup.makeContainer())
        } catch {
            preconditionFailure(
                "Unable to create the live persistence container: \(error.localizedDescription)"
            )
        }
    }()

    public static let testValue: PersistenceClient = {
        do {
            return try .inMemory()
        } catch {
            preconditionFailure(
                "Unable to create in-memory test persistence: \(error.localizedDescription)"
            )
        }
    }()
}

import SwiftData

extension DependencyValues {
    public var persistence: PersistenceClient {
        get { self[PersistenceClient.self] }
        set { self[PersistenceClient.self] = newValue }
    }
}
