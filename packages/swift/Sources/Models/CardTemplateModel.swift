import Core
import Foundation
import SwiftData

/// A persistable card template. Defines how an entry becomes a reviewable card.
@Model
public final class CardTemplateModel {
    #Unique<CardTemplateModel>([\.definitionID])

    /// Stable identifier matching the `CardTemplateDefinition.id`.
    public var definitionID: String

    public var entryType: EntryTypeModel?

    public var name: String

    /// JSON-encoded `[Slot]` — which fields to show on the prompt.
    public var promptSlotsData: Data

    /// The response mode for this template.
    public var responseModeRaw: String

    /// JSON-encoded `EvaluatorConfig`.
    public var evaluatorConfigData: Data

    /// JSON-encoded `[FieldRef]` — which fields the evaluator checks against.
    public var targetFieldsData: Data

    /// XP awarded for a perfect score.
    public var xpValue: Double

    @Relationship(deleteRule: .cascade, inverse: \CardModel.template)
    public var cards: [CardModel] = []

    @Relationship(inverse: \DeckModel.cardTemplates)
    public var decks: [DeckModel] = []

    public var createdAt: Date

    public init(
        definitionID: String,
        name: String,
        responseModeRaw: String,
        xpValue: Double,
        promptSlotsData: Data = Data(),
        evaluatorConfigData: Data = Data(),
        targetFieldsData: Data = Data(),
        createdAt: Date = .now
    ) {
        self.definitionID = definitionID
        self.name = name
        self.responseModeRaw = responseModeRaw
        self.xpValue = xpValue
        self.promptSlotsData = promptSlotsData
        self.evaluatorConfigData = evaluatorConfigData
        self.targetFieldsData = targetFieldsData
        self.createdAt = createdAt
    }
}

extension CardTemplateModel {
    public func decodedResponseMode() throws -> ResponseMode {
        try ModelDataCodec.decodeEnum(
            ResponseMode.self,
            rawValue: responseModeRaw,
            model: "CardTemplateModel",
            field: "responseModeRaw"
        )
    }

    public func decodedPromptSlots() throws -> [Slot] {
        try ModelDataCodec.decode(
            [Slot].self,
            from: promptSlotsData,
            model: "CardTemplateModel",
            field: "promptSlotsData"
        )
    }

    public func setPromptSlots(_ promptSlots: [Slot]) throws {
        promptSlotsData = try ModelDataCodec.encode(
            promptSlots,
            model: "CardTemplateModel",
            field: "promptSlotsData"
        )
    }

    public func decodedEvaluatorConfig() throws -> EvaluatorConfig {
        try ModelDataCodec.decode(
            EvaluatorConfig.self,
            from: evaluatorConfigData,
            model: "CardTemplateModel",
            field: "evaluatorConfigData"
        )
    }

    public func setEvaluatorConfig(_ evaluatorConfig: EvaluatorConfig) throws {
        evaluatorConfigData = try ModelDataCodec.encode(
            evaluatorConfig,
            model: "CardTemplateModel",
            field: "evaluatorConfigData"
        )
    }

    public func decodedTargetFields() throws -> [FieldRef] {
        try ModelDataCodec.decode(
            [FieldRef].self,
            from: targetFieldsData,
            model: "CardTemplateModel",
            field: "targetFieldsData"
        )
    }

    public func setTargetFields(_ targetFields: [FieldRef]) throws {
        targetFieldsData = try ModelDataCodec.encode(
            targetFields,
            model: "CardTemplateModel",
            field: "targetFieldsData"
        )
    }

    /// Convenience initializer from a `CardTemplateDefinition`.
    public convenience init(from definition: CardTemplateDefinition, entryType: EntryTypeModel) throws {
        self.init(
            definitionID: definition.id,
            name: definition.name,
            responseModeRaw: definition.responseMode.rawValue,
            xpValue: definition.xpValue
        )
        self.entryType = entryType
        try setPromptSlots(definition.promptSlots)
        try setEvaluatorConfig(definition.evaluatorConfig)
        try setTargetFields(definition.targetFields)
    }
}
