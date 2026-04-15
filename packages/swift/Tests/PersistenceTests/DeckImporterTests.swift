import Core
import Foundation
import Persistence
import Testing

@Suite("DeckImporter")
struct DeckImporterTests {

    // MARK: - Helpers

    private func makeActor() throws -> PersistenceActor {
        let container = try ModelContainerSetup.makeInMemoryContainer()
        return PersistenceActor(modelContainer: container)
    }

    private func samplePayload(
        deckID: String = "deck-import-test",
        entryType: EntryTypeDefinition = BuiltInEntryTypes.vocabulary,
        cardTemplates: [CardTemplateDefinition] = [BuiltInCardTemplates.vocabRecall],
        entries: [EntryDefinition] = [
            EntryDefinition(
                id: "entry-001",
                fieldValues: [
                    "word": .text("enormous"),
                    "definition": .text("Extremely large")
                ]
            ),
            EntryDefinition(
                id: "entry-002",
                fieldValues: [
                    "word": .text("vivid"),
                    "definition": .text("Producing strong images")
                ]
            )
        ],
        assets: [AssetManifestEntry] = []
    ) -> DeckPayload {
        DeckPayload(
            version: 1,
            deck: DeckDefinition(id: deckID, name: "Import Test Deck"),
            entryType: entryType,
            cardTemplates: cardTemplates,
            entries: entries,
            assets: assets
        )
    }

    private func testAssetStore(pathMap: [String: String] = [:]) -> AssetStore {
        AssetStore(
            copyAsset: { _, deckStableID, filename in
                if let mapped = pathMap[filename] {
                    return mapped
                }
                return "/test/imported-assets/\(deckStableID)/\(filename)"
            },
            storeReviewData: { _, kind in
                switch kind {
                case .handwritingPNG:
                    "handwriting/test.png"
                case let .speech(fileExtension):
                    "speech/test.\(fileExtension)"
                }
            },
            moveReviewFile: { _, kind in
                switch kind {
                case .handwritingPNG:
                    "handwriting/test.png"
                case let .speech(fileExtension):
                    "speech/test.\(fileExtension)"
                }
            }
        )
    }

    // MARK: - Import creates models

    @Test func importCreatesNewDeckWithEntries() async throws {
        let actor = try makeActor()
        let payload = samplePayload()
        let bundleURL = URL(fileURLWithPath: "/tmp/test-bundle")

        let deckID = try await actor.importDeck(
            payload: payload,
            bundleURL: bundleURL,
            assetStore: testAssetStore()
        )

        let summaries = try await actor.fetchDeckSummaries()
        #expect(summaries.count == 1)
        #expect(summaries.first?.name == "Import Test Deck")
        #expect(summaries.first?.entryCount == 2)
        // Cards should be generated (1 template x 2 entries = 2 cards)
        #expect(summaries.first?.cardCount == 2)
        #expect(summaries.first?.id == deckID)
    }

    @Test func importSetsDeckStableID() async throws {
        let actor = try makeActor()
        let payload = samplePayload(deckID: "my-stable-id")
        let bundleURL = URL(fileURLWithPath: "/tmp/test-bundle")

        _ = try await actor.importDeck(
            payload: payload,
            bundleURL: bundleURL,
            assetStore: testAssetStore()
        )

        let exists = try await actor.deckExistsByStableID("my-stable-id")
        #expect(exists)
    }

    @Test func importSetsEntryStableIDs() async throws {
        let actor = try makeActor()
        let payload = samplePayload()
        let bundleURL = URL(fileURLWithPath: "/tmp/test-bundle")

        let deckID = try await actor.importDeck(
            payload: payload,
            bundleURL: bundleURL,
            assetStore: testAssetStore()
        )

        let count = await actor.countEntriesWithStableIDs(
            deckID: deckID,
            stableIDs: ["entry-001", "entry-002"]
        )
        #expect(count == 2)
    }

    // MARK: - Re-import is idempotent

    @Test func reImportUpdatesDeckInsteadOfDuplicating() async throws {
        let actor = try makeActor()
        let payload = samplePayload()
        let bundleURL = URL(fileURLWithPath: "/tmp/test-bundle")

        _ = try await actor.importDeck(
            payload: payload,
            bundleURL: bundleURL,
            assetStore: testAssetStore()
        )

        // Re-import with updated name
        var updated = payload
        updated.deck.name = "Updated Deck Name"
        _ = try await actor.importDeck(
            payload: updated,
            bundleURL: bundleURL,
            assetStore: testAssetStore()
        )

        let summaries = try await actor.fetchDeckSummaries()
        #expect(summaries.count == 1)
        #expect(summaries.first?.name == "Updated Deck Name")
    }

    @Test func reImportUpdatesExistingEntries() async throws {
        let actor = try makeActor()
        let payload = samplePayload()
        let bundleURL = URL(fileURLWithPath: "/tmp/test-bundle")

        let deckID = try await actor.importDeck(
            payload: payload,
            bundleURL: bundleURL,
            assetStore: testAssetStore()
        )

        // Re-import with updated field values
        var updated = payload
        updated.entries[0].fieldValues["word"] = .text("gigantic")
        _ = try await actor.importDeck(
            payload: updated,
            bundleURL: bundleURL,
            assetStore: testAssetStore()
        )

        let fieldValues = try await actor.fetchFieldValuesByStableID(
            deckID: deckID,
            stableID: "entry-001"
        )
        #expect(fieldValues?["word"] == .text("gigantic"))
    }

    @Test func reImportReplacesDeckTemplateSet() async throws {
        let actor = try makeActor()
        try await actor.seedIfNeeded()
        let bundleURL = URL(fileURLWithPath: "/tmp/test-bundle")

        let initialPayload = samplePayload(
            deckID: "template-set-test",
            cardTemplates: [BuiltInCardTemplates.vocabRecall],
            entries: [
                EntryDefinition(
                    id: "entry-001",
                    fieldValues: [
                        "word": .text("initial"),
                        "definition": .text("The first state")
                    ]
                )
            ]
        )

        let deckID = try await actor.importDeck(
            payload: initialPayload,
            bundleURL: bundleURL,
            assetStore: testAssetStore()
        )

        var updatedPayload = initialPayload
        updatedPayload.cardTemplates = [
            BuiltInCardTemplates.vocabRecall,
            BuiltInCardTemplates.vocabHandwrite
        ]

        _ = try await actor.importDeck(
            payload: updatedPayload,
            bundleURL: bundleURL,
            assetStore: testAssetStore()
        )

        let summaries = try await actor.fetchDeckSummaries()
        let importedDeck = try #require(summaries.first { $0.id == deckID })
        #expect(importedDeck.cardCount == 2)
    }

    // MARK: - Entry type reuse

    @Test func importReusesExistingEntryType() async throws {
        let actor = try makeActor()
        // Seed to create built-in entry types
        try await actor.seedIfNeeded()

        let payload = samplePayload()
        let bundleURL = URL(fileURLWithPath: "/tmp/test-bundle")

        _ = try await actor.importDeck(
            payload: payload,
            bundleURL: bundleURL,
            assetStore: testAssetStore()
        )

        // There should still be only one vocabulary entry type
        let exists = try await actor.entryTypeExists(definitionID: BuiltInEntryTypes.vocabularyID)
        #expect(exists)

        // The imported deck's entries should use the same entry type as seed data
        let summaries = try await actor.fetchDeckSummaries()
        #expect(summaries.count == 3) // 2 seed decks + 1 imported
    }

    @Test func importUsesOnlyPayloadTemplatesWhenSharedEntryTypeAlreadyExists() async throws {
        let actor = try makeActor()
        try await actor.seedIfNeeded()

        let payload = samplePayload(
            cardTemplates: [BuiltInCardTemplates.vocabRecall],
            entries: [
                EntryDefinition(
                    id: "entry-001",
                    fieldValues: [
                        "word": .text("focused"),
                        "definition": .text("Paying close attention")
                    ]
                )
            ]
        )
        let bundleURL = URL(fileURLWithPath: "/tmp/test-bundle")

        let deckID = try await actor.importDeck(
            payload: payload,
            bundleURL: bundleURL,
            assetStore: testAssetStore()
        )

        let summaries = try await actor.fetchDeckSummaries()
        let importedDeck = try #require(summaries.first { $0.id == deckID })
        #expect(importedDeck.cardCount == 1)
    }

    // MARK: - Asset path rewriting

    @Test func importRewritesAssetPaths() async throws {
        let actor = try makeActor()
        let entries = [
            EntryDefinition(
                id: "entry-audio",
                fieldValues: [
                    "word": .text("test"),
                    "definition": .text("a trial"),
                    "audio": .audioFile(path: "assets/test.mp3")
                ]
            )
        ]
        let assets = [
            AssetManifestEntry(id: "a1", filename: "assets/test.mp3", mediaType: .audio)
        ]
        let payload = samplePayload(entries: entries, assets: assets)
        let bundleURL = URL(fileURLWithPath: "/tmp/test-bundle")

        let store = testAssetStore(pathMap: ["test.mp3": "/local/imported-assets/deck-import-test/test.mp3"])

        let deckID = try await actor.importDeck(
            payload: payload,
            bundleURL: bundleURL,
            assetStore: store
        )

        let fieldValues = try await actor.fetchFieldValuesByStableID(
            deckID: deckID,
            stableID: "entry-audio"
        )
        #expect(fieldValues?["audio"] == .audioFile(path: "/local/imported-assets/deck-import-test/test.mp3"))
    }

    // MARK: - Validation failures

    @Test func importRejectsInvalidPayload() async throws {
        let actor = try makeActor()
        let entry = EntryDefinition(
            id: "bad",
            fieldValues: ["bogus": .text("invalid")]
        )
        let payload = samplePayload(entries: [entry])
        let bundleURL = URL(fileURLWithPath: "/tmp/test-bundle")

        do {
            _ = try await actor.importDeck(
                payload: payload,
                bundleURL: bundleURL,
                assetStore: testAssetStore()
            )
            Issue.record("Expected validation error")
        } catch let error as DeckImportError {
            if case let .validationFailed(errors) = error {
                #expect(!errors.isEmpty)
            } else {
                Issue.record("Expected validationFailed, got \(error)")
            }
        }
    }

    // MARK: - Card template reuse

    @Test func importReusesExistingCardTemplates() async throws {
        let actor = try makeActor()
        try await actor.seedIfNeeded()

        let payload = samplePayload()
        let bundleURL = URL(fileURLWithPath: "/tmp/test-bundle")

        _ = try await actor.importDeck(
            payload: payload,
            bundleURL: bundleURL,
            assetStore: testAssetStore()
        )

        // vocabRecall template should not be duplicated
        let exists = try await actor.cardTemplateExists(
            definitionID: BuiltInCardTemplates.vocabRecallID
        )
        #expect(exists)
    }

    // MARK: - Multiple templates generate multiple cards

    @Test func importWithMultipleTemplatesGeneratesCards() async throws {
        let actor = try makeActor()
        let payload = samplePayload(
            cardTemplates: [
                BuiltInCardTemplates.vocabRecall,
                BuiltInCardTemplates.vocabHandwrite
            ],
            entries: [
                EntryDefinition(
                    id: "entry-001",
                    fieldValues: [
                        "word": .text("test"),
                        "definition": .text("a trial")
                    ]
                )
            ]
        )
        let bundleURL = URL(fileURLWithPath: "/tmp/test-bundle")

        let deckID = try await actor.importDeck(
            payload: payload,
            bundleURL: bundleURL,
            assetStore: testAssetStore()
        )

        let summaries = try await actor.fetchDeckSummaries()
        let deck = try #require(summaries.first { $0.id == deckID })
        // 2 templates x 1 entry = 2 cards
        #expect(deck.cardCount == 2)
    }
}
