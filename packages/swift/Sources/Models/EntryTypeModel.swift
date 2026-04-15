import Core
import Foundation
import SwiftData

/// A persistable entry type schema. Instances define the structure of entries in a deck.
@Model
public final class EntryTypeModel {
    #Unique<EntryTypeModel>([\.definitionID])

    /// Stable identifier matching the `EntryTypeDefinition.id`.
    public var definitionID: String

    public var name: String
    public var typeDescription: String

    /// JSON-encoded `[FieldDefinition]` from Core.
    /// SwiftData doesn't natively store arrays of value types, so we encode.
    public var fieldsData: Data

    @Relationship(deleteRule: .cascade, inverse: \EntryModel.entryType)
    public var entries: [EntryModel] = []

    @Relationship(deleteRule: .cascade, inverse: \CardTemplateModel.entryType)
    public var cardTemplates: [CardTemplateModel] = []

    @Relationship(inverse: \DeckModel.entryType)
    public var decks: [DeckModel] = []

    public var createdAt: Date

    public init(
        definitionID: String,
        name: String,
        typeDescription: String = "",
        fieldsData: Data = Data(),
        createdAt: Date = .now
    ) {
        self.definitionID = definitionID
        self.name = name
        self.typeDescription = typeDescription
        self.fieldsData = fieldsData
        self.createdAt = createdAt
    }
}

extension EntryTypeModel {
    /// Decode the stored fields into `[FieldDefinition]`.
    public func decodedFields() throws -> [FieldDefinition] {
        try ModelDataCodec.decode(
            [FieldDefinition].self,
            from: fieldsData,
            model: "EntryTypeModel",
            field: "fieldsData"
        )
    }

    public func setFields(_ fields: [FieldDefinition]) throws {
        fieldsData = try ModelDataCodec.encode(
            fields,
            model: "EntryTypeModel",
            field: "fieldsData"
        )
    }

    /// Convenience initializer from a `EntryTypeDefinition`.
    public convenience init(from definition: EntryTypeDefinition) throws {
        self.init(
            definitionID: definition.id,
            name: definition.name,
            typeDescription: definition.description
        )
        try setFields(definition.fields)
    }
}
