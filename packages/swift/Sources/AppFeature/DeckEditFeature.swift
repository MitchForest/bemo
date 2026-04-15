import ComposableArchitecture
import Persistence
import SwiftData

@Reducer
public struct DeckEditFeature {
    @ObservableState
    public struct State: Equatable, Sendable {
        public var name: String
        public var description: String
        public var isNew: Bool
        public var deckID: PersistentIdentifier?
        public var isSaving = false
        public var saveError: String?

        /// Create state for a new deck.
        public init() {
            self.name = ""
            self.description = ""
            self.isNew = true
            self.deckID = nil
        }

        /// Create state for editing an existing deck.
        public init(deckID: PersistentIdentifier, name: String, description: String) {
            self.name = name
            self.description = description
            self.isNew = false
            self.deckID = deckID
        }
    }

    public enum Action: Sendable {
        case nameChanged(String)
        case descriptionChanged(String)
        case saveTapped
        case saveCompleted(PersistentIdentifier)
        case saveFailed(String)
        case dismissTapped
    }

    @Dependency(\.persistence) var persistence

    public init() {}

    public var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case let .nameChanged(name):
                state.name = name
                state.saveError = nil
                return .none

            case let .descriptionChanged(description):
                state.description = description
                return .none

            case .saveTapped:
                let name = state.name.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !name.isEmpty else {
                    state.saveError = "Deck name is required."
                    return .none
                }

                state.isSaving = true
                state.saveError = nil

                if state.isNew {
                    let description = state.description
                    let actor = persistence.actor
                    return .run { send in
                        do {
                            let deckID = try await actor.createDeckReturningID(
                                name: name,
                                description: description
                            )
                            await send(.saveCompleted(deckID))
                        } catch {
                            await send(.saveFailed(error.localizedDescription))
                        }
                    }
                } else if let deckID = state.deckID {
                    let description = state.description
                    let actor = persistence.actor
                    return .run { send in
                        do {
                            try await actor.updateDeck(
                                deckID,
                                name: name,
                                description: description
                            )
                            await send(.saveCompleted(deckID))
                        } catch {
                            await send(.saveFailed(error.localizedDescription))
                        }
                    }
                }
                return .none

            case .saveCompleted:
                state.isSaving = false
                return .none

            case let .saveFailed(message):
                state.isSaving = false
                state.saveError = message
                return .none

            case .dismissTapped:
                return .none
            }
        }
    }
}
