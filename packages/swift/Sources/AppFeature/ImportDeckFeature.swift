import ComposableArchitecture
import Foundation
import Persistence
import SwiftData

@Reducer
public struct ImportDeckFeature {
    @ObservableState
    public struct State: Equatable, Sendable {
        public var isImporting = false
        public var isPickerPresented = false
        public var importError: String?
        public var importedDeckName: String?

        public init() {}
    }

    public enum Action: Sendable {
        case importTapped
        case pickerDismissed
        case bundleSelected(URL)
        case importCompleted(String)
        case importFailed(String)
        case feedbackDismissed
    }

    @Dependency(\.deckImport) var deckImport
    @Dependency(\.persistence) var persistence

    public init() {}

    public var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case .importTapped:
                state.isPickerPresented = true
                state.importError = nil
                state.importedDeckName = nil
                return .none

            case .pickerDismissed:
                state.isPickerPresented = false
                return .none

            case let .bundleSelected(url):
                state.isPickerPresented = false
                state.isImporting = true
                state.importError = nil
                state.importedDeckName = nil
                let importClient = deckImport
                let actor = persistence.actor
                return .run { send in
                    do {
                        let deckID = try await importClient.importBundle(url)
                        // Fetch deck name via Sendable-safe summary
                        let summaries = try await actor.fetchDeckSummaries()
                        let deckName = summaries.first { $0.id == deckID }?.name ?? "Imported Deck"
                        await send(.importCompleted(deckName))
                    } catch {
                        await send(.importFailed(error.localizedDescription))
                    }
                }

            case let .importCompleted(name):
                state.isImporting = false
                state.importedDeckName = name
                return .none

            case let .importFailed(message):
                state.isImporting = false
                state.importError = message
                state.importedDeckName = nil
                return .none

            case .feedbackDismissed:
                state.importError = nil
                state.importedDeckName = nil
                return .none
            }
        }
    }
}
