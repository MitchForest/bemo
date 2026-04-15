import Core
import Foundation
import SwiftData

/// Client for importing a deck bundle into the local database.
/// Used by AppFeature to trigger imports from a file picker.
public struct DeckImportClient: Sendable {
    /// Import a deck bundle from the given directory URL.
    /// Returns the PersistentIdentifier of the imported deck.
    public var importBundle: @Sendable (
        _ bundleURL: URL
    ) async throws -> PersistentIdentifier

    public init(
        importBundle: @escaping @Sendable (URL) async throws -> PersistentIdentifier
    ) {
        self.importBundle = importBundle
    }
}

extension DeckImportClient {
    /// Create a live client backed by a PersistenceActor and AssetStore.
    public static func live(
        actor: PersistenceActor,
        assetStore: AssetStore
    ) -> DeckImportClient {
        DeckImportClient { bundleURL in
            let hasSecurityScope = bundleURL.startAccessingSecurityScopedResource()
            defer {
                if hasSecurityScope {
                    bundleURL.stopAccessingSecurityScopedResource()
                }
            }

            let jsonURL = bundleURL.appendingPathComponent("deck.json")

            guard FileManager.default.fileExists(atPath: jsonURL.path) else {
                throw DeckImportError.payloadNotFound
            }

            let data: Data
            do {
                data = try Data(contentsOf: jsonURL)
            } catch {
                throw DeckImportError.decodingFailed(error.localizedDescription)
            }

            let payload: DeckPayload
            do {
                payload = try JSONDecoder().decode(DeckPayload.self, from: data)
            } catch {
                throw DeckImportError.decodingFailed(error.localizedDescription)
            }

            if payload.version != 1 {
                throw DeckImportError.unsupportedVersion(payload.version)
            }

            return try await actor.importDeck(
                payload: payload,
                bundleURL: bundleURL,
                assetStore: assetStore
            )
        }
    }
}
