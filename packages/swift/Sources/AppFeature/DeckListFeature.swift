import ComposableArchitecture
import Persistence
import SwiftData

@Reducer
public struct DeckListFeature {
    @ObservableState
    public struct State: Equatable, Sendable {
        public var decks: [DeckSummary] = []
        public var isLoading = true
        public var loadError: String?

        @Presents public var deckEdit: DeckEditFeature.State?
        public var importDeck = ImportDeckFeature.State()

        public init(
            decks: [DeckSummary] = [],
            isLoading: Bool = true,
            loadError: String? = nil
        ) {
            self.decks = decks
            self.isLoading = isLoading
            self.loadError = loadError
        }
    }

    public enum Action: Sendable {
        case onAppear
        case decksLoaded([DeckSummary])
        case loadFailed(String)
        case deckTapped(PersistentIdentifier)
        case createDeckTapped
        case deckEdit(PresentationAction<DeckEditFeature.Action>)
        case importDeck(ImportDeckFeature.Action)
    }

    @Dependency(\.persistence) var persistence

    public init() {}

    public var body: some ReducerOf<Self> {
        Scope(state: \.importDeck, action: \.importDeck) {
            ImportDeckFeature()
        }

        Reduce { state, action in
            switch action {
            case .onAppear:
                state.isLoading = true
                state.loadError = nil
                let actor = persistence.actor
                return .run { send in
                    do {
                        let summaries = try await actor.fetchDeckSummaries()
                        await send(.decksLoaded(summaries))
                    } catch {
                        await send(.loadFailed(error.localizedDescription))
                    }
                }

            case let .decksLoaded(rows):
                state.decks = rows
                state.isLoading = false
                state.loadError = nil
                return .none

            case let .loadFailed(message):
                state.decks = []
                state.isLoading = false
                state.loadError = message
                return .none

            case .deckTapped:
                return .none

            case .createDeckTapped:
                state.deckEdit = DeckEditFeature.State()
                return .none

            case .deckEdit(.presented(.dismissTapped)):
                state.deckEdit = nil
                return .none

            case .deckEdit(.presented(.saveCompleted)):
                state.deckEdit = nil
                return .send(.onAppear)

            case .deckEdit:
                return .none

            case .importDeck(.importCompleted):
                return .send(.onAppear)

            case .importDeck:
                return .none
            }
        }
        .ifLet(\.$deckEdit, action: \.deckEdit) {
            DeckEditFeature()
        }
    }
}
