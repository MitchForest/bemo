import Foundation

/// A template that produces a reviewable card from an entry.
/// Defines what to show, how the user responds, and how to grade.
public struct CardTemplateDefinition: Sendable, Equatable, Hashable, Identifiable, Codable {
    public var id: String
    public var entryTypeID: String
    public var name: String

    /// Which fields to show on the prompt side, and how.
    public var promptSlots: [Slot]

    /// How the user responds.
    public var responseMode: ResponseMode

    /// How the response is evaluated.
    public var evaluatorConfig: EvaluatorConfig

    /// Which fields the evaluator checks the response against.
    public var targetFields: [FieldRef]

    /// XP awarded for a perfect score on this template.
    public var xpValue: Double

    public init(
        id: String = UUID().uuidString,
        entryTypeID: String,
        name: String,
        promptSlots: [Slot],
        responseMode: ResponseMode,
        evaluatorConfig: EvaluatorConfig,
        targetFields: [FieldRef],
        xpValue: Double
    ) {
        self.id = id
        self.entryTypeID = entryTypeID
        self.name = name
        self.promptSlots = promptSlots
        self.responseMode = responseMode
        self.evaluatorConfig = evaluatorConfig
        self.targetFields = targetFields
        self.xpValue = xpValue
    }
}

/// A rendering instruction for a prompt: "show field X as modality Y."
public struct Slot: Sendable, Equatable, Hashable, Codable {
    /// The name of the field to display.
    public var fieldName: String

    /// How to render this field in the prompt.
    public var modality: SlotModality

    public init(fieldName: String, modality: SlotModality) {
        self.fieldName = fieldName
        self.modality = modality
    }
}

/// How a slot renders a field in the card prompt.
public enum SlotModality: String, Sendable, Equatable, Hashable, Codable, CaseIterable {
    case text
    case audio
    case image
}

/// A reference to a field by name within an entry type.
public struct FieldRef: Sendable, Equatable, Hashable, Codable {
    public var fieldName: String

    public init(fieldName: String) {
        self.fieldName = fieldName
    }
}

/// Configuration for which evaluator(s) to use on a card template.
public struct EvaluatorConfig: Sendable, Equatable, Hashable, Codable {
    /// Ordered evaluator types to try. First confident result wins.
    public var evaluatorChain: [EvaluatorType]

    /// Acceptance threshold for fuzzy matching (0.0–1.0).
    public var fuzzyThreshold: Double?

    public init(evaluatorChain: [EvaluatorType], fuzzyThreshold: Double? = nil) {
        self.evaluatorChain = evaluatorChain
        self.fuzzyThreshold = fuzzyThreshold
    }
}

/// The available evaluator implementations.
public enum EvaluatorType: String, Sendable, Equatable, Hashable, Codable, CaseIterable {
    case exactMatch
    case fuzzyMatch
    case numericMatch
    case ocrMatch
    case speechMatch
    case llmSemantic
    case llmUsage
    case llmRubric
    case selfGraded
}
