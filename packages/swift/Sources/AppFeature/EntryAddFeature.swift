import ComposableArchitecture
import Core
import Persistence
import SwiftData

@Reducer
public struct EntryAddFeature {
    @ObservableState
    public struct State: Equatable, Sendable {
        public var deckID: PersistentIdentifier

        /// The entry type's PersistentIdentifier (for createEntry calls).
        public var entryTypeID: PersistentIdentifier?

        /// Fields from the entry type schema.
        public var entryTypeFields: [FieldDefinition] = []

        /// User input per field name (raw text).
        public var fieldInputs: [String: String] = [:]

        /// Names of card templates that will generate cards.
        public var templatePreviews: [String] = []

        public var isLoading = true
        public var isSaving = false
        public var saveError: String?

        public init(deckID: PersistentIdentifier) {
            self.deckID = deckID
        }
    }

    public enum Action: Sendable {
        case onAppear
        case schemaLoaded(EntrySchemaSnapshot)
        case loadFailed(String)
        case fieldChanged(name: String, value: String)
        case saveTapped
        case saveCompleted
        case saveFailed(String)
        case dismissTapped
    }

    @Dependency(\.persistence) var persistence

    public init() {}

    public var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case .onAppear:
                let deckID = state.deckID
                let actor = persistence.actor
                return .run { send in
                    do {
                        guard let schema = try await actor.fetchEntrySchemaForDeck(deckID) else {
                            await send(.loadFailed("No entry type found for this deck."))
                            return
                        }
                        await send(.schemaLoaded(schema))
                    } catch {
                        await send(.loadFailed(error.localizedDescription))
                    }
                }

            case let .schemaLoaded(schema):
                state.entryTypeID = schema.entryTypeID
                state.entryTypeFields = schema.fields
                state.templatePreviews = schema.templateNames
                state.isLoading = false
                // Initialize inputs for editable fields
                for field in schema.fields where isEditableField(field) {
                    state.fieldInputs[field.name] = ""
                }
                return .none

            case let .loadFailed(message):
                state.isLoading = false
                state.saveError = message
                return .none

            case let .fieldChanged(name, value):
                state.fieldInputs[name] = value
                state.saveError = nil
                return .none

            case .saveTapped:
                guard let entryTypeID = state.entryTypeID else {
                    state.saveError = "Entry type not loaded."
                    return .none
                }

                // Build field values from inputs
                var fieldValues: [String: FieldValue] = [:]
                for field in state.entryTypeFields {
                    guard let input = state.fieldInputs[field.name],
                          !input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    else { continue }

                    let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
                    switch field.type {
                    case .number:
                        if let number = Double(trimmed) {
                            fieldValues[field.name] = .number(number)
                        }
                    case .enum:
                        fieldValues[field.name] = .option(trimmed)
                    default:
                        fieldValues[field.name] = .text(trimmed)
                    }
                }

                // Check required fields
                if let missingField = state.entryTypeFields
                    .first(where: { $0.required && fieldValues[$0.name] == nil }) {
                    state.saveError = "\(missingField.name) is required."
                    return .none
                }

                state.isSaving = true
                state.saveError = nil

                let deckID = state.deckID
                let capturedFieldValues = fieldValues
                let actor = persistence.actor
                return .run { send in
                    do {
                        try await actor.createEntryVoid(
                            deckID: deckID,
                            entryTypeID: entryTypeID,
                            fieldValues: capturedFieldValues
                        )
                        await send(.saveCompleted)
                    } catch {
                        await send(.saveFailed(error.localizedDescription))
                    }
                }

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

/// Whether a field type is editable in the manual entry UI.
/// Audio and image fields are import-only.
func isEditableField(_ field: FieldDefinition) -> Bool {
    switch field.type {
    case .audio, .audioPassage, .image:
        false
    default:
        true
    }
}
