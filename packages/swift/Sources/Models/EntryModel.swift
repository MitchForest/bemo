import Core
import Foundation
import SwiftData

/// An instance of an entry type — the actual study content.
/// One entry can produce many cards (one per card template).
@Model
public final class EntryModel {
    /// Stable external identifier from the authoring system. Nil for seed/manual entries.
    public var stableID: String?

    public var entryType: EntryTypeModel?
    public var deck: DeckModel?

    /// JSON-encoded `[String: FieldValue]` mapping field names to typed values.
    public var fieldValuesData: Data

    public var tags: [String]

    public var createdAt: Date
    public var modifiedAt: Date

    @Relationship(deleteRule: .cascade, inverse: \CardModel.entry)
    public var cards: [CardModel] = []

    public init(
        stableID: String? = nil,
        fieldValuesData: Data = Data(),
        tags: [String] = [],
        createdAt: Date = .now,
        modifiedAt: Date = .now
    ) {
        self.stableID = stableID
        self.fieldValuesData = fieldValuesData
        self.tags = tags
        self.createdAt = createdAt
        self.modifiedAt = modifiedAt
    }
}

extension EntryModel {
    /// Decode the stored field values into typed data.
    public func decodedFieldValues() throws -> [String: FieldValue] {
        try ModelDataCodec.decode(
            [String: FieldValue].self,
            from: fieldValuesData,
            model: "EntryModel",
            field: "fieldValuesData"
        )
    }

    public func setFieldValues(_ fieldValues: [String: FieldValue]) throws {
        fieldValuesData = try ModelDataCodec.encode(
            fieldValues,
            model: "EntryModel",
            field: "fieldValuesData"
        )
    }

    /// Get the value of a specific field by name.
    public func decodedValue(for fieldName: String) throws -> FieldValue? {
        try decodedFieldValues()[fieldName]
    }

    public func displayValue(for fieldName: String) throws -> String? {
        try decodedValue(for: fieldName)?.displayText
    }
}
