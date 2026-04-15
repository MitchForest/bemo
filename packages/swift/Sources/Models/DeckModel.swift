import Foundation
import SwiftData

/// A collection of entries that can be studied together.
@Model
public final class DeckModel {
    /// Stable external identifier from the authoring system. Nil for seed/manual decks.
    public var stableID: String?

    public var name: String
    public var deckDescription: String

    /// The entry schema used by this deck.
    public var entryType: EntryTypeModel?

    /// The card templates this deck uses to generate cards from entries.
    public var cardTemplates: [CardTemplateModel] = []

    @Relationship(deleteRule: .cascade, inverse: \EntryModel.deck)
    public var entries: [EntryModel] = []

    /// Default session length in number of cards.
    public var sessionCardLimit: Int

    /// Whether scaffolded difficulty is enabled for this deck.
    public var scaffoldingEnabled: Bool

    public var createdAt: Date
    public var modifiedAt: Date

    public init(
        stableID: String? = nil,
        name: String,
        deckDescription: String = "",
        sessionCardLimit: Int = 20,
        scaffoldingEnabled: Bool = true,
        createdAt: Date = .now,
        modifiedAt: Date = .now
    ) {
        self.stableID = stableID
        self.name = name
        self.deckDescription = deckDescription
        self.sessionCardLimit = sessionCardLimit
        self.scaffoldingEnabled = scaffoldingEnabled
        self.createdAt = createdAt
        self.modifiedAt = modifiedAt
    }
}
