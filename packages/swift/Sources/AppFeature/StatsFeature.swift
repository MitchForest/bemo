import ComposableArchitecture
import Persistence
import SwiftData

@Reducer
public struct StatsFeature {
    @ObservableState
    public struct State: Equatable, Sendable {
        public var deckID: PersistentIdentifier
        public var deckName: String
        public var stats: DeckStatsSnapshot?
        public var isLoading: Bool = true
        public var loadError: String?

        public init(deckID: PersistentIdentifier, deckName: String) {
            self.deckID = deckID
            self.deckName = deckName
        }
    }

    public enum Action: Sendable {
        case onAppear
        case statsLoaded(DeckStatsSnapshot)
        case loadFailed(String)
    }

    @Dependency(\.persistence) var persistence

    public init() {}

    public var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case .onAppear:
                let deckID = state.deckID
                state.isLoading = true
                state.loadError = nil
                let actor = persistence.actor
                return .run { send in
                    do {
                        let stats = try await actor.fetchDeckStats(deckID: deckID)
                        await send(.statsLoaded(stats))
                    } catch {
                        await send(.loadFailed(error.localizedDescription))
                    }
                }

            case let .statsLoaded(stats):
                state.stats = stats
                state.isLoading = false
                state.loadError = nil
                return .none

            case let .loadFailed(message):
                state.isLoading = false
                state.loadError = message
                return .none
            }
        }
    }
}
