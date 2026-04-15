import Core
import Foundation
import Models
import SwiftData

/// Errors during deck import.
public enum DeckImportError: Error, Sendable, Equatable {
    case payloadNotFound
    case decodingFailed(String)
    case validationFailed([PayloadValidationError])
    case assetCopyFailed(filename: String, reason: String)
    case unsupportedVersion(Int)
}

extension DeckImportError: LocalizedError {
    public var errorDescription: String? {
        switch self {
        case .payloadNotFound:
            "No deck.json found in the selected bundle."
        case let .decodingFailed(description):
            "Failed to decode deck payload: \(description)"
        case let .validationFailed(errors):
            "Deck payload has \(errors.count) validation error(s)."
        case let .assetCopyFailed(filename, reason):
            "Failed to copy asset '\(filename)': \(reason)"
        case let .unsupportedVersion(version):
            "Unsupported payload version: \(version)"
        }
    }
}

extension PersistenceActor {

    /// Import a deck payload, creating or updating models and copying assets.
    /// Returns the PersistentIdentifier of the imported deck.
    @discardableResult
    public func importDeck(
        payload: DeckPayload,
        bundleURL: URL,
        assetStore: AssetStore
    ) async throws -> PersistentIdentifier {
        // 1. Validate
        let errors = DeckPayloadValidator.validate(payload)
        if !errors.isEmpty {
            throw DeckImportError.validationFailed(errors)
        }

        // 2. Resolve or create entry type
        let entryType: EntryTypeModel
        if let existing = try fetchEntryType(definitionID: payload.entryType.id) {
            entryType = existing
        } else {
            entryType = try EntryTypeModel(from: payload.entryType)
            modelContext.insert(entryType)
        }

        // 3. Resolve or create card templates
        var resolvedTemplates: [CardTemplateModel] = []
        for templateDef in payload.cardTemplates {
            if let existing = try fetchCardTemplate(definitionID: templateDef.id) {
                resolvedTemplates.append(existing)
            } else {
                let template = try CardTemplateModel(from: templateDef, entryType: entryType)
                modelContext.insert(template)
                resolvedTemplates.append(template)
            }
        }

        // 4. Resolve or create deck
        let deck: DeckModel
        if let existing = try fetchDeckByStableID(payload.deck.id) {
            existing.name = payload.deck.name
            existing.deckDescription = payload.deck.description
            existing.sessionCardLimit = payload.deck.sessionCardLimit
            existing.scaffoldingEnabled = payload.deck.scaffoldingEnabled
            existing.modifiedAt = .now
            existing.entryType = entryType
            existing.cardTemplates = resolvedTemplates
            deck = existing
        } else {
            deck = DeckModel(
                stableID: payload.deck.id,
                name: payload.deck.name,
                deckDescription: payload.deck.description,
                sessionCardLimit: payload.deck.sessionCardLimit,
                scaffoldingEnabled: payload.deck.scaffoldingEnabled
            )
            deck.entryType = entryType
            deck.cardTemplates = resolvedTemplates
            modelContext.insert(deck)
        }

        // 5. Copy assets and build path rewrite map
        var pathMap: [String: String] = [:]
        for asset in payload.assets {
            let sourceURL = bundleURL.appendingPathComponent(asset.filename)
            let localFilename = URL(fileURLWithPath: asset.filename).lastPathComponent
            do {
                let localPath = try await assetStore.copyAsset(
                    sourceURL,
                    payload.deck.id,
                    localFilename
                )
                pathMap[asset.filename] = localPath
            } catch {
                throw DeckImportError.assetCopyFailed(
                    filename: asset.filename,
                    reason: error.localizedDescription
                )
            }
        }

        // 6. Create or update entries
        let existingStableIDs = Set(payload.entries.map(\.id))
        let existingEntries = try fetchEntriesByStableIDs(
            deckID: deck.persistentModelID,
            stableIDs: existingStableIDs
        )

        for entryDef in payload.entries {
            let rewrittenFieldValues = rewriteAssetPaths(
                in: entryDef.fieldValues,
                using: pathMap
            )

            if let existing = existingEntries[entryDef.id] {
                // Update existing entry
                try existing.setFieldValues(rewrittenFieldValues)
                existing.tags = entryDef.tags
                existing.modifiedAt = .now

                // Recreate cards if templates may have changed
                for card in existing.cards {
                    modelContext.delete(card)
                }
                for template in deck.cardTemplates {
                    let card = CardModel()
                    card.entry = existing
                    card.template = template
                    modelContext.insert(card)
                }
            } else {
                try createImportedEntry(
                    deck: deck,
                    entryType: entryType,
                    stableID: entryDef.id,
                    fieldValues: rewrittenFieldValues,
                    tags: entryDef.tags
                )
            }
        }

        // 7. Save
        try modelContext.save()

        return deck.persistentModelID
    }
}

// MARK: - Path rewriting

/// Replace relative asset paths in FieldValues with absolute local paths.
private func rewriteAssetPaths(
    in fieldValues: [String: FieldValue],
    using pathMap: [String: String]
) -> [String: FieldValue] {
    var result = fieldValues
    for (key, value) in fieldValues {
        switch value {
        case let .audioFile(path):
            if let rewritten = pathMap[path] {
                result[key] = .audioFile(path: rewritten)
            }
        case let .audioPassageFile(path):
            if let rewritten = pathMap[path] {
                result[key] = .audioPassageFile(path: rewritten)
            }
        case let .imageFile(path):
            if let rewritten = pathMap[path] {
                result[key] = .imageFile(path: rewritten)
            }
        default:
            break
        }
    }
    return result
}
