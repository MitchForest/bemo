import AppFeature
import ComposableArchitecture
import Core
import Foundation
import Persistence
import Testing

@Suite("IngestionBoundary")
@MainActor
struct IngestionBoundaryTests {
    private func makeSeededPersistence() async throws -> PersistenceClient {
        let persistence = try PersistenceClient.inMemory()
        try await persistence.actor.seedIfNeeded()
        return persistence
    }

    // MARK: - DeckEditFeature

    @Test func deckEditCreatesNewDeck() async throws {
        let persistence = try PersistenceClient.inMemory()

        let store = TestStore(initialState: DeckEditFeature.State()) {
            DeckEditFeature()
        } withDependencies: {
            $0.persistence = persistence
        }

        await store.send(.nameChanged("My New Deck")) {
            $0.name = "My New Deck"
        }
        await store.send(.descriptionChanged("A test deck")) {
            $0.description = "A test deck"
        }
        await store.send(.saveTapped) {
            $0.isSaving = true
        }

        await store.receive(\.saveCompleted) {
            $0.isSaving = false
        }

        // Verify deck was created
        let decks = try await persistence.actor.fetchDeckSummaries()
        #expect(decks.count == 1)
        #expect(decks.first?.name == "My New Deck")
    }

    @Test func deckEditRejectsEmptyName() async {
        let store = TestStore(initialState: DeckEditFeature.State()) {
            DeckEditFeature()
        }

        await store.send(.saveTapped) {
            $0.saveError = "Deck name is required."
        }
    }

    @Test func deckEditUpdatesDeck() async throws {
        let persistence = try await makeSeededPersistence()
        let deck = try #require(try await persistence.actor.fetchDeckSummaries().first)

        let store = TestStore(
            initialState: DeckEditFeature.State(
                deckID: deck.id,
                name: deck.name,
                description: deck.description
            )
        ) {
            DeckEditFeature()
        } withDependencies: {
            $0.persistence = persistence
        }

        await store.send(.nameChanged("Updated Name")) {
            $0.name = "Updated Name"
        }
        await store.send(.saveTapped) {
            $0.isSaving = true
        }

        await store.receive(\.saveCompleted) {
            $0.isSaving = false
        }

        // Verify deck was updated
        let updated = try #require(try await persistence.actor.fetchDeckSummaries().first { $0.id == deck.id })
        #expect(updated.name == "Updated Name")
    }

    // MARK: - EntryAddFeature

    @Test func entryAddLoadsFieldsOnAppear() async throws {
        let persistence = try await makeSeededPersistence()
        let deck = try #require(
            try await persistence.actor.fetchDeckSummaries().first { $0.name == "Starter Vocabulary" }
        )

        // Pre-fetch the expected schema so we know what to expect
        let schema = try #require(try await persistence.actor.fetchEntrySchemaForDeck(deck.id))

        let store = TestStore(initialState: EntryAddFeature.State(deckID: deck.id)) {
            EntryAddFeature()
        } withDependencies: {
            $0.persistence = persistence
        }

        await store.send(.onAppear)
        await store.receive(\.schemaLoaded) {
            $0.entryTypeID = schema.entryTypeID
            $0.entryTypeFields = schema.fields
            $0.templatePreviews = schema.templateNames
            $0.isLoading = false
            // Initialize editable fields
            for field in schema.fields {
                switch field.type {
                case .audio, .audioPassage, .image:
                    break
                default:
                    $0.fieldInputs[field.name] = ""
                }
            }
        }
    }

    @Test func entryAddLoadsFieldsForEmptyManualDeck() async throws {
        let persistence = try PersistenceClient.inMemory()
        let deckID = try await persistence.actor.createDeckReturningID(
            name: "Manual QA Deck",
            description: "Created in-app"
        )
        let schema = try #require(try await persistence.actor.fetchEntrySchemaForDeck(deckID))

        let store = TestStore(initialState: EntryAddFeature.State(deckID: deckID)) {
            EntryAddFeature()
        } withDependencies: {
            $0.persistence = persistence
        }

        await store.send(.onAppear)
        await store.receive(\.schemaLoaded) {
            $0.entryTypeID = schema.entryTypeID
            $0.entryTypeFields = schema.fields
            $0.templatePreviews = schema.templateNames
            $0.isLoading = false
            for field in schema.fields {
                switch field.type {
                case .audio, .audioPassage, .image:
                    break
                default:
                    $0.fieldInputs[field.name] = ""
                }
            }
        }
    }

    @Test func entryAddSavesEntry() async throws {
        let persistence = try await makeSeededPersistence()
        let deck = try #require(
            try await persistence.actor.fetchDeckSummaries().first { $0.name == "Starter Vocabulary" }
        )
        let originalEntryCount = deck.entryCount

        // Pre-load schema snapshot
        let schema = try #require(try await persistence.actor.fetchEntrySchemaForDeck(deck.id))

        var initialState = EntryAddFeature.State(deckID: deck.id)
        initialState.entryTypeID = schema.entryTypeID
        initialState.entryTypeFields = schema.fields
        initialState.templatePreviews = schema.templateNames
        initialState.isLoading = false
        initialState.fieldInputs = [
            "word": "brilliant",
            "definition": "Very bright or talented"
        ]

        let store = TestStore(initialState: initialState) {
            EntryAddFeature()
        } withDependencies: {
            $0.persistence = persistence
        }

        await store.send(.saveTapped) {
            $0.isSaving = true
        }

        await store.receive(\.saveCompleted) {
            $0.isSaving = false
        }

        // Verify entry was created with cards
        let updatedDeck = try #require(
            try await persistence.actor.fetchDeckSummaries().first { $0.id == deck.id }
        )
        #expect(updatedDeck.entryCount == originalEntryCount + 1)
    }

    @Test func entryAddSavesFirstEntryInManualDeck() async throws {
        let persistence = try PersistenceClient.inMemory()
        let deckID = try await persistence.actor.createDeckReturningID(
            name: "Manual QA Deck",
            description: "Created in-app"
        )
        let deck = try #require(
            try await persistence.actor.fetchDeckSummaries().first { $0.id == deckID }
        )
        let schema = try #require(try await persistence.actor.fetchEntrySchemaForDeck(deckID))

        var initialState = EntryAddFeature.State(deckID: deckID)
        initialState.entryTypeID = schema.entryTypeID
        initialState.entryTypeFields = schema.fields
        initialState.templatePreviews = schema.templateNames
        initialState.isLoading = false
        initialState.fieldInputs = [
            "word": "explicit",
            "definition": "Clearly stated"
        ]

        let store = TestStore(initialState: initialState) {
            EntryAddFeature()
        } withDependencies: {
            $0.persistence = persistence
        }

        await store.send(.saveTapped) {
            $0.isSaving = true
        }

        await store.receive(\.saveCompleted) {
            $0.isSaving = false
        }

        let updatedDeck = try #require(
            try await persistence.actor.fetchDeckSummaries().first { $0.id == deck.id }
        )
        #expect(updatedDeck.entryCount == 1)
        #expect(updatedDeck.cardCount == schema.templateNames.count)
    }

    @Test func entryAddRejectsEmptyRequiredField() async throws {
        let persistence = try await makeSeededPersistence()
        let deck = try #require(
            try await persistence.actor.fetchDeckSummaries().first { $0.name == "Starter Vocabulary" }
        )

        let schema = try #require(try await persistence.actor.fetchEntrySchemaForDeck(deck.id))

        var initialState = EntryAddFeature.State(deckID: deck.id)
        initialState.entryTypeID = schema.entryTypeID
        initialState.entryTypeFields = schema.fields
        initialState.isLoading = false
        initialState.fieldInputs = [
            "word": "test",
            "definition": ""  // empty required field
        ]

        let store = TestStore(initialState: initialState) {
            EntryAddFeature()
        } withDependencies: {
            $0.persistence = persistence
        }

        await store.send(.saveTapped) {
            $0.saveError = "definition is required."
        }
    }

    // MARK: - ImportDeckFeature

    @Test func importDeckShowsPickerOnTap() async {
        let store = TestStore(initialState: ImportDeckFeature.State()) {
            ImportDeckFeature()
        }

        await store.send(.importTapped) {
            $0.isPickerPresented = true
        }
    }

    @Test func importDeckHandlesSuccess() async throws {
        let persistence = try await makeSeededPersistence()
        let decks = try await persistence.actor.fetchDeckSummaries()
        let firstDeck = try #require(decks.first)

        let store = TestStore(initialState: ImportDeckFeature.State()) {
            ImportDeckFeature()
        } withDependencies: {
            $0.deckImport = DeckImportClient { _ in firstDeck.id }
            $0.persistence = persistence
        }

        await store.send(.bundleSelected(URL(fileURLWithPath: "/tmp/test"))) {
            $0.isImporting = true
        }

        await store.receive(\.importCompleted) {
            $0.isImporting = false
            $0.importedDeckName = firstDeck.name
        }
    }

    @Test func importDeckHandlesFailure() async throws {
        let persistence = try PersistenceClient.inMemory()
        let store = TestStore(initialState: ImportDeckFeature.State()) {
            ImportDeckFeature()
        } withDependencies: {
            $0.deckImport = DeckImportClient { _ in
                throw DeckImportError.payloadNotFound
            }
            $0.persistence = persistence
        }

        await store.send(.bundleSelected(URL(fileURLWithPath: "/tmp/test"))) {
            $0.isImporting = true
        }

        await store.receive(\.importFailed) {
            $0.isImporting = false
            $0.importError = DeckImportError.payloadNotFound.localizedDescription
        }
    }

    // MARK: - EntryListFeature delete

    @Test func entryListDeleteRefreshes() async throws {
        let persistence = try await makeSeededPersistence()
        let deck = try #require(
            try await persistence.actor.fetchDeckSummaries().first { $0.name == "Starter Vocabulary" }
        )
        let entries = try await persistence.actor.fetchEntrySummaries(deckID: deck.id)
        let entryToDelete = try #require(entries.first)

        var initialState = EntryListFeature.State(deckID: deck.id, deckName: deck.name)
        initialState.entries = entries
        initialState.isLoading = false

        let store = TestStore(initialState: initialState) {
            EntryListFeature()
        } withDependencies: {
            $0.persistence = persistence
        }

        await store.send(.deleteEntryTapped(entryToDelete.id))
        await store.receive(\.deleteCompleted)

        // Triggers reload
        await store.receive(\.onAppear) {
            $0.isLoading = true
        }

        let refreshed = try await persistence.actor.fetchEntrySummaries(deckID: deck.id)
        await store.receive(\.loaded) {
            $0.entries = refreshed
            $0.isLoading = false
        }

        #expect(refreshed.count == entries.count - 1)
    }
}
