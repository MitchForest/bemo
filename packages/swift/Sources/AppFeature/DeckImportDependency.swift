import ComposableArchitecture
import Persistence
import SwiftData

extension DeckImportClient: DependencyKey {
    public static var liveValue: DeckImportClient {
        @Dependency(\.persistence) var persistence
        @Dependency(\.assetStore) var assetStore
        return .live(actor: persistence.actor, assetStore: assetStore)
    }

    public static let testValue = DeckImportClient { _ in
        fatalError("DeckImportClient.testValue must be overridden in tests")
    }
}

extension DependencyValues {
    public var deckImport: DeckImportClient {
        get { self[DeckImportClient.self] }
        set { self[DeckImportClient.self] = newValue }
    }
}
