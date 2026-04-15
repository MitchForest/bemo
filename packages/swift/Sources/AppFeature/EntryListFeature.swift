import ComposableArchitecture
import Persistence
import SwiftData

@Reducer
public struct EntryListFeature {
    @ObservableState
    public struct State: Equatable, Sendable {
        public var deckID: PersistentIdentifier
        public var deckName: String
        public var entries: [EntrySummary] = []
        public var isLoading = true
        public var loadError: String?

        @Presents public var addEntry: EntryAddFeature.State?

        public init(deckID: PersistentIdentifier, deckName: String) {
            self.deckID = deckID
            self.deckName = deckName
        }
    }

    public enum Action: Sendable {
        case onAppear
        case loaded([EntrySummary])
        case loadFailed(String)
        case addEntryTapped
        case addEntry(PresentationAction<EntryAddFeature.Action>)
        case deleteEntryTapped(PersistentIdentifier)
        case deleteCompleted
        case deleteFailed(String)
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
                        let entries = try await actor.fetchEntrySummaries(deckID: deckID)
                        await send(.loaded(entries))
                    } catch {
                        await send(.loadFailed(error.localizedDescription))
                    }
                }

            case let .loaded(entries):
                state.entries = entries
                state.isLoading = false
                state.loadError = nil
                return .none

            case let .loadFailed(message):
                state.entries = []
                state.isLoading = false
                state.loadError = message
                return .none

            case .addEntryTapped:
                state.addEntry = EntryAddFeature.State(deckID: state.deckID)
                return .none

            case .addEntry(.presented(.dismissTapped)):
                state.addEntry = nil
                return .none

            case .addEntry(.presented(.saveCompleted)):
                state.addEntry = nil
                return .send(.onAppear)

            case .addEntry:
                return .none

            case let .deleteEntryTapped(entryID):
                let actor = persistence.actor
                return .run { send in
                    do {
                        try await actor.deleteEntry(entryID)
                        await send(.deleteCompleted)
                    } catch {
                        await send(.deleteFailed(error.localizedDescription))
                    }
                }

            case .deleteCompleted:
                return .send(.onAppear)

            case let .deleteFailed(message):
                state.loadError = message
                return .none
            }
        }
        .ifLet(\.$addEntry, action: \.addEntry) {
            EntryAddFeature()
        }
    }
}
