import Core
import Foundation
import Testing

@Suite("DeckPayload")
struct DeckPayloadTests {

    // MARK: - Helpers

    private static func samplePayload(
        version: Int = 1,
        entries: [EntryDefinition]? = nil,
        assets: [AssetManifestEntry] = []
    ) -> DeckPayload {
        DeckPayload(
            version: version,
            deck: DeckDefinition(
                id: "deck-test-001",
                name: "Test Deck",
                description: "A test deck."
            ),
            entryType: BuiltInEntryTypes.vocabulary,
            cardTemplates: [BuiltInCardTemplates.vocabRecall],
            entries: entries ?? [
                EntryDefinition(
                    id: "entry-001",
                    fieldValues: [
                        "word": .text("enormous"),
                        "definition": .text("Extremely large")
                    ]
                )
            ],
            assets: assets
        )
    }

    // MARK: - Round-trip encoding

    @Test func payloadRoundTripsThroughJSON() throws {
        let payload = Self.samplePayload()
        let data = try JSONEncoder().encode(payload)
        let decoded = try JSONDecoder().decode(DeckPayload.self, from: data)
        #expect(decoded == payload)
    }

    @Test func payloadWithAssetsRoundTrips() throws {
        let payload = Self.samplePayload(
            entries: [
                EntryDefinition(
                    id: "entry-001",
                    fieldValues: [
                        "word": .text("enormous"),
                        "definition": .text("Extremely large"),
                        "audio": .audioFile(path: "assets/enormous.mp3")
                    ]
                )
            ],
            assets: [
                AssetManifestEntry(id: "asset-001", filename: "assets/enormous.mp3", mediaType: .audio)
            ]
        )
        let data = try JSONEncoder().encode(payload)
        let decoded = try JSONDecoder().decode(DeckPayload.self, from: data)
        #expect(decoded == payload)
    }

    @Test func emptyEntriesAndAssetsRoundTrip() throws {
        let payload = Self.samplePayload(entries: [], assets: [])
        let data = try JSONEncoder().encode(payload)
        let decoded = try JSONDecoder().decode(DeckPayload.self, from: data)
        #expect(decoded.entries.isEmpty)
        #expect(decoded.assets.isEmpty)
    }

    @Test func deckDefinitionDefaultValues() {
        let def = DeckDefinition(id: "d1", name: "Test")
        #expect(def.description.isEmpty)
        #expect(def.sessionCardLimit == 20)
        #expect(def.scaffoldingEnabled == true)
    }

    @Test func entryDefinitionDefaultTags() {
        let entry = EntryDefinition(id: "e1", fieldValues: ["word": .text("hi")])
        #expect(entry.tags.isEmpty)
    }

    @Test func assetMediaTypeRoundTrips() {
        for mediaType in AssetMediaType.allCases {
            #expect(AssetMediaType(rawValue: mediaType.rawValue) == mediaType)
        }
    }

    // MARK: - Sendable conformance

    private func assertSendable<T: Sendable>(_: T.Type) {}

    @Test func payloadTypesAreSendable() {
        assertSendable(DeckPayload.self)
        assertSendable(DeckDefinition.self)
        assertSendable(EntryDefinition.self)
        assertSendable(AssetManifestEntry.self)
        assertSendable(AssetMediaType.self)
        assertSendable(PayloadValidationError.self)
    }
}

// MARK: - Validation

@Suite("DeckPayloadValidator")
struct DeckPayloadValidatorTests {

    private static func validPayload(
        version: Int = 1,
        cardTemplates: [CardTemplateDefinition]? = nil,
        entries: [EntryDefinition]? = nil,
        assets: [AssetManifestEntry] = []
    ) -> DeckPayload {
        DeckPayload(
            version: version,
            deck: DeckDefinition(id: "deck-1", name: "Test"),
            entryType: BuiltInEntryTypes.vocabulary,
            cardTemplates: cardTemplates ?? [BuiltInCardTemplates.vocabRecall],
            entries: entries ?? [
                EntryDefinition(
                    id: "e1",
                    fieldValues: [
                        "word": .text("test"),
                        "definition": .text("a trial")
                    ]
                )
            ],
            assets: assets
        )
    }

    @Test func validPayloadPassesWithNoErrors() {
        let errors = DeckPayloadValidator.validate(Self.validPayload())
        #expect(errors.isEmpty)
    }

    @Test func unsupportedVersionFlagged() {
        let payload = Self.validPayload(version: 99)
        let errors = DeckPayloadValidator.validate(payload)
        #expect(errors.contains(.unsupportedVersion(99)))
    }

    @Test func templateEntryTypeMismatchFlagged() {
        let badTemplate = CardTemplateDefinition(
            id: "bad-template",
            entryTypeID: "wrong-type-id",
            name: "Bad",
            promptSlots: [],
            responseMode: .recall,
            evaluatorConfig: EvaluatorConfig(evaluatorChain: [.selfGraded]),
            targetFields: [],
            xpValue: 0.25
        )
        let payload = Self.validPayload(cardTemplates: [badTemplate])
        let errors = DeckPayloadValidator.validate(payload)
        #expect(errors.contains(.templateEntryTypeMismatch(
            templateID: "bad-template",
            expected: BuiltInEntryTypes.vocabularyID,
            got: "wrong-type-id"
        )))
    }

    @Test func missingRequiredFieldFlagged() {
        // Vocabulary requires "word" and "definition"
        let entry = EntryDefinition(
            id: "e1",
            fieldValues: ["word": .text("test")]  // missing "definition"
        )
        let payload = Self.validPayload(entries: [entry])
        let errors = DeckPayloadValidator.validate(payload)
        #expect(errors.contains(.missingRequiredField(entryID: "e1", fieldName: "definition")))
    }

    @Test func unknownFieldFlagged() {
        let entry = EntryDefinition(
            id: "e1",
            fieldValues: [
                "word": .text("test"),
                "definition": .text("a trial"),
                "bogusField": .text("should not be here")
            ]
        )
        let payload = Self.validPayload(entries: [entry])
        let errors = DeckPayloadValidator.validate(payload)
        #expect(errors.contains(.unknownField(entryID: "e1", fieldName: "bogusField")))
    }

    @Test func missingAssetReferenceFlagged() {
        let entry = EntryDefinition(
            id: "e1",
            fieldValues: [
                "word": .text("test"),
                "definition": .text("a trial"),
                "audio": .audioFile(path: "assets/missing.mp3")
            ]
        )
        // No assets in manifest
        let payload = Self.validPayload(entries: [entry], assets: [])
        let errors = DeckPayloadValidator.validate(payload)
        #expect(errors.contains(.missingAsset(entryID: "e1", referencedPath: "assets/missing.mp3")))
    }

    @Test func assetReferenceWithMatchingManifestPasses() {
        let entry = EntryDefinition(
            id: "e1",
            fieldValues: [
                "word": .text("test"),
                "definition": .text("a trial"),
                "audio": .audioFile(path: "assets/test.mp3")
            ]
        )
        let assets = [
            AssetManifestEntry(id: "a1", filename: "assets/test.mp3", mediaType: .audio)
        ]
        let payload = Self.validPayload(entries: [entry], assets: assets)
        let errors = DeckPayloadValidator.validate(payload)
        #expect(errors.isEmpty)
    }

    @Test func duplicateEntryIDsFlagged() {
        let entries = [
            EntryDefinition(id: "dup", fieldValues: ["word": .text("a"), "definition": .text("b")]),
            EntryDefinition(id: "dup", fieldValues: ["word": .text("c"), "definition": .text("d")])
        ]
        let payload = Self.validPayload(entries: entries)
        let errors = DeckPayloadValidator.validate(payload)
        #expect(errors.contains(.duplicateID(kind: "entry", id: "dup")))
    }

    @Test func duplicateTemplateIDsFlagged() {
        let t1 = CardTemplateDefinition(
            id: "dup-t",
            entryTypeID: BuiltInEntryTypes.vocabularyID,
            name: "T1",
            promptSlots: [],
            responseMode: .recall,
            evaluatorConfig: EvaluatorConfig(evaluatorChain: [.selfGraded]),
            targetFields: [],
            xpValue: 0.25
        )
        let t2 = CardTemplateDefinition(
            id: "dup-t",
            entryTypeID: BuiltInEntryTypes.vocabularyID,
            name: "T2",
            promptSlots: [],
            responseMode: .recall,
            evaluatorConfig: EvaluatorConfig(evaluatorChain: [.selfGraded]),
            targetFields: [],
            xpValue: 0.25
        )
        let payload = Self.validPayload(cardTemplates: [t1, t2])
        let errors = DeckPayloadValidator.validate(payload)
        #expect(errors.contains(.duplicateID(kind: "cardTemplate", id: "dup-t")))
    }

    @Test func duplicateAssetIDsFlagged() {
        let assets = [
            AssetManifestEntry(id: "dup-a", filename: "assets/a.mp3", mediaType: .audio),
            AssetManifestEntry(id: "dup-a", filename: "assets/b.mp3", mediaType: .audio)
        ]
        let payload = Self.validPayload(assets: assets)
        let errors = DeckPayloadValidator.validate(payload)
        #expect(errors.contains(.duplicateID(kind: "asset", id: "dup-a")))
    }

    @Test func optionalFieldsDoNotTriggerMissingRequired() {
        // Entry with only required fields, no optional ones — should pass
        let entry = EntryDefinition(
            id: "e1",
            fieldValues: [
                "word": .text("test"),
                "definition": .text("a trial")
            ]
        )
        let payload = Self.validPayload(entries: [entry])
        let errors = DeckPayloadValidator.validate(payload)
        #expect(errors.isEmpty)
    }

    @Test func emptyEntriesArrayPassesValidation() {
        let payload = Self.validPayload(entries: [])
        let errors = DeckPayloadValidator.validate(payload)
        #expect(errors.isEmpty)
    }

    @Test func multipleErrorsReturnedAtOnce() {
        let entry = EntryDefinition(
            id: "e1",
            fieldValues: [
                // missing "word" and "definition" (both required)
                "bogus": .text("bad")
            ]
        )
        let payload = Self.validPayload(version: 99, entries: [entry])
        let errors = DeckPayloadValidator.validate(payload)
        // Should have: unsupported version + missing word + missing definition + unknown field
        #expect(errors.count >= 4)
    }
}
