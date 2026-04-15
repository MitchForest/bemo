import Foundation

/// A schema definition for an entry type (e.g., Vocabulary, Math Fact).
/// Entry types are user-definable in the future; the app ships with built-in ones.
public struct EntryTypeDefinition: Sendable, Equatable, Hashable, Identifiable, Codable {
    public var id: String
    public var name: String
    public var description: String
    public var fields: [FieldDefinition]

    public init(id: String = UUID().uuidString, name: String, description: String = "", fields: [FieldDefinition]) {
        self.id = id
        self.name = name
        self.description = description
        self.fields = fields
    }
}

/// A field within an entry type schema.
public struct FieldDefinition: Sendable, Equatable, Hashable, Identifiable, Codable {
    public var id: String
    public var name: String
    public var type: FieldType
    public var required: Bool
    // Describes how this field can be auto-generated from other fields.
    public var generationHint: GenerationHint? // periphery:ignore

    public init(
        id: String = UUID().uuidString,
        name: String,
        type: FieldType,
        required: Bool = true,
        generationHint: GenerationHint? = nil
    ) {
        self.id = id
        self.name = name
        self.type = type
        self.required = required
        self.generationHint = generationHint
    }
}

/// Describes how a field can be auto-generated from other fields.
public struct GenerationHint: Sendable, Equatable, Hashable, Codable {
    // The method of generation.
    public var method: GenerationMethod // periphery:ignore

    // Which field(s) to use as input for generation.
    public var sourceFieldNames: [String] // periphery:ignore

    public init(method: GenerationMethod, sourceFieldNames: [String] = []) {
        self.method = method
        self.sourceFieldNames = sourceFieldNames
    }
}

public enum GenerationMethod: String, Sendable, Equatable, Hashable, Codable, CaseIterable {
    /// Generate text via LLM (definition from word, example sentence, etc.)
    case llmText
    /// Generate audio via TTS from a text field.
    case tts
    /// Generate an image (cloud-only for now).
    case imageGeneration
    /// Generate distractors for multiple choice from correct answer + domain.
    case distractors
}
