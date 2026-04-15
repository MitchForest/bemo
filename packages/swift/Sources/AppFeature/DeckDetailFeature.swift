import ComposableArchitecture
import Persistence
import SwiftData

@Reducer
public struct DeckDetailFeature {
    @ObservableState
    public struct State: Equatable, Sendable {
        public var deckID: PersistentIdentifier
        public var name: String
        public var description: String
        public var entryCount: Int = 0
        public var cardCount: Int = 0
        public var dueCount: Int = 0
        public var entries: [EntrySummary] = []
        public var isLoading = true
        public var loadError: String?

        @Presents public var deckEdit: DeckEditFeature.State?

        public init(deckID: PersistentIdentifier, name: String, description: String = "") {
            self.deckID = deckID
            self.name = name
            self.description = description
        }
    }

    public enum Action: Sendable {
        case onAppear
        case loaded(DeckDetailSummary)
        case loadFailed(String)
        case viewEntriesTapped
        case viewStatsTapped
        case startReviewTapped
        case editDeckTapped
        case deckEdit(PresentationAction<DeckEditFeature.Action>)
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
                        if let detail = try await actor.fetchDeckDetail(id: deckID) {
                            await send(.loaded(detail))
                        } else {
                            await send(.loadFailed("The selected deck could not be found."))
                        }
                    } catch {
                        await send(.loadFailed(error.localizedDescription))
                    }
                }

            case let .loaded(detail):
                state.name = detail.name
                state.description = detail.description
                state.entryCount = detail.entryCount
                state.cardCount = detail.cardCount
                state.dueCount = detail.dueCount
                state.entries = detail.entries
                state.isLoading = false
                state.loadError = nil
                return .none

            case let .loadFailed(message):
                state.isLoading = false
                state.loadError = message
                return .none

            case .viewEntriesTapped:
                return .none

            case .viewStatsTapped:
                return .none

            case .startReviewTapped:
                return .none

            case .editDeckTapped:
                state.deckEdit = DeckEditFeature.State(
                    deckID: state.deckID,
                    name: state.name,
                    description: state.description
                )
                return .none

            case .deckEdit(.presented(.dismissTapped)):
                state.deckEdit = nil
                return .none

            case .deckEdit(.presented(.saveCompleted)):
                state.deckEdit = nil
                return .send(.onAppear)

            case .deckEdit:
                return .none
            }
        }
        .ifLet(\.$deckEdit, action: \.deckEdit) {
            DeckEditFeature()
        }
    }
}
