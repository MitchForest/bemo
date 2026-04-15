import Foundation

/// Top-level import format for a pre-authored deck.
/// One payload = one deck with its entry type, card templates, entries, and assets.
public struct DeckPayload: Sendable, Equatable, Codable {
    /// Schema version. Currently 1.
    public var version: Int

    /// Deck metadata.
    public var deck: DeckDefinition

    /// The entry type schema used by entries in this deck.
    public var entryType: EntryTypeDefinition

    /// Card templates that generate reviewable cards from entries.
    public var cardTemplates: [CardTemplateDefinition]

    /// Authored entries with field values.
    public var entries: [EntryDefinition]

    /// Manifest of bundled asset files (audio, images).
    public var assets: [AssetManifestEntry]

    public init(
        version: Int = 1,
        deck: DeckDefinition,
        entryType: EntryTypeDefinition,
        cardTemplates: [CardTemplateDefinition],
        entries: [EntryDefinition],
        assets: [AssetManifestEntry] = []
    ) {
        self.version = version
        self.deck = deck
        self.entryType = entryType
        self.cardTemplates = cardTemplates
        self.entries = entries
        self.assets = assets
    }
}

/// Metadata for the deck being imported.
public struct DeckDefinition: Sendable, Equatable, Hashable, Codable {
    /// Stable external identifier set by the authoring system.
    public var id: String

    public var name: String
    public var description: String
    public var sessionCardLimit: Int
    public var scaffoldingEnabled: Bool

    public init(
        id: String,
        name: String,
        description: String = "",
        sessionCardLimit: Int = 20,
        scaffoldingEnabled: Bool = true
    ) {
        self.id = id
        self.name = name
        self.description = description
        self.sessionCardLimit = sessionCardLimit
        self.scaffoldingEnabled = scaffoldingEnabled
    }
}

/// One authored entry in the payload.
public struct EntryDefinition: Sendable, Equatable, Codable, Identifiable {
    /// Stable external identifier set by the authoring system.
    public var id: String

    /// Field name to typed value mapping.
    public var fieldValues: [String: FieldValue]

    public var tags: [String]

    public init(
        id: String,
        fieldValues: [String: FieldValue],
        tags: [String] = []
    ) {
        self.id = id
        self.fieldValues = fieldValues
        self.tags = tags
    }
}

/// One bundled asset file in the payload manifest.
public struct AssetManifestEntry: Sendable, Equatable, Hashable, Codable, Identifiable {
    /// Stable asset identifier.
    public var id: String

    /// Relative path within the bundle (e.g., "assets/enormous.mp3").
    public var filename: String

    // Media type of the asset.
    public var mediaType: AssetMediaType // periphery:ignore

    public init(id: String, filename: String, mediaType: AssetMediaType) {
        self.id = id
        self.filename = filename
        self.mediaType = mediaType
    }
}

/// Media type for bundled assets.
public enum AssetMediaType: String, Sendable, Equatable, Hashable, Codable, CaseIterable {
    case audio
    case image
}
