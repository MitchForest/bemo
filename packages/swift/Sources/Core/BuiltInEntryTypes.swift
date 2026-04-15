/// Built-in entry type and card template definitions that ship with the app.
public enum BuiltInEntryTypes {

    // MARK: - Vocabulary

    public static let vocabularyID = "builtin-vocabulary"

    public static let vocabulary = EntryTypeDefinition(
        id: vocabularyID,
        name: "Vocabulary",
        description: "Word, definition, example sentence, part of speech, audio, image.",
        fields: [
            FieldDefinition(id: "vocab-word", name: "word", type: .text),
            FieldDefinition(id: "vocab-definition", name: "definition", type: .text),
            FieldDefinition(
                id: "vocab-example",
                name: "exampleSentence",
                type: .text,
                required: false,
                generationHint: GenerationHint(method: .llmText, sourceFieldNames: ["word", "definition"])
            ),
            FieldDefinition(
                id: "vocab-pos",
                name: "partOfSpeech",
                type: .enum,
                required: false,
                generationHint: GenerationHint(method: .llmText, sourceFieldNames: ["word"])
            ),
            FieldDefinition(
                id: "vocab-audio",
                name: "audio",
                type: .audio,
                required: false,
                generationHint: GenerationHint(method: .tts, sourceFieldNames: ["word"])
            ),
            FieldDefinition(
                id: "vocab-image",
                name: "image",
                type: .image,
                required: false,
                generationHint: GenerationHint(method: .imageGeneration, sourceFieldNames: ["word", "definition"])
            )
        ]
    )

    // MARK: - Math Fact

    public static let mathFactID = "builtin-mathfact"

    public static let mathFact = EntryTypeDefinition(
        id: mathFactID,
        name: "Math Fact",
        description: "Arithmetic problem and answer.",
        fields: [
            FieldDefinition(id: "math-problem", name: "problem", type: .text),
            FieldDefinition(id: "math-answer", name: "answer", type: .number),
            FieldDefinition(
                id: "math-operation",
                name: "operationType",
                type: .enum,
                required: false
            )
        ]
    )

    // MARK: - Reading Comprehension

    public static let readingComprehensionID = "builtin-reading-comprehension"

    public static let readingComprehension = EntryTypeDefinition(
        id: readingComprehensionID,
        name: "Reading Comprehension",
        description: "Passage, optional audio passage, question, and answer.",
        fields: [
            FieldDefinition(id: "reading-passage", name: "passage", type: .passage),
            FieldDefinition(
                id: "reading-audio-passage",
                name: "audioPassage",
                type: .audioPassage,
                required: false,
                generationHint: GenerationHint(method: .tts, sourceFieldNames: ["passage"])
            ),
            FieldDefinition(id: "reading-question", name: "question", type: .text),
            FieldDefinition(id: "reading-answer", name: "answer", type: .text)
        ]
    )

    // MARK: - Math Word Problem

    public static let mathWordProblemID = "builtin-math-word-problem"

    public static let mathWordProblem = EntryTypeDefinition(
        id: mathWordProblemID,
        name: "Math Word Problem",
        description: "Problem statement, final answer, and optional explanation.",
        fields: [
            FieldDefinition(id: "math-word-problem", name: "problem", type: .text),
            FieldDefinition(id: "math-word-answer", name: "answer", type: .text),
            FieldDefinition(
                id: "math-word-explanation",
                name: "explanation",
                type: .richText,
                required: false
            )
        ]
    )

    public static let all: [EntryTypeDefinition] = [
        vocabulary,
        mathFact,
        readingComprehension,
        mathWordProblem
    ]
}

// MARK: - Built-in Card Templates

public enum BuiltInCardTemplates {

    // MARK: - Vocabulary templates

    public static let vocabRecallID = "builtin-vocab-recall"
    public static let vocabHandwriteID = "builtin-vocab-handwrite"
    public static let vocabSpeakID = "builtin-vocab-speak"
    public static let vocabComposeID = "builtin-vocab-compose"

    public static let vocabRecall = CardTemplateDefinition(
        id: vocabRecallID,
        entryTypeID: BuiltInEntryTypes.vocabularyID,
        name: "Recall",
        promptSlots: [
            Slot(fieldName: "definition", modality: .text)
        ],
        responseMode: .recall,
        evaluatorConfig: EvaluatorConfig(evaluatorChain: [.selfGraded]),
        targetFields: [FieldRef(fieldName: "word")],
        xpValue: 0.25
    )

    public static let vocabHandwrite = CardTemplateDefinition(
        id: vocabHandwriteID,
        entryTypeID: BuiltInEntryTypes.vocabularyID,
        name: "Handwrite the Word",
        promptSlots: [
            Slot(fieldName: "definition", modality: .text),
            Slot(fieldName: "audio", modality: .audio)
        ],
        responseMode: .handwrite,
        evaluatorConfig: EvaluatorConfig(
            evaluatorChain: [.ocrMatch, .fuzzyMatch],
            fuzzyThreshold: 0.8
        ),
        targetFields: [FieldRef(fieldName: "word")],
        xpValue: 0.5
    )

    public static let vocabSpeak = CardTemplateDefinition(
        id: vocabSpeakID,
        entryTypeID: BuiltInEntryTypes.vocabularyID,
        name: "Speak the Word",
        promptSlots: [
            Slot(fieldName: "definition", modality: .text)
        ],
        responseMode: .speak,
        evaluatorConfig: EvaluatorConfig(
            evaluatorChain: [.speechMatch, .fuzzyMatch],
            fuzzyThreshold: 0.7
        ),
        targetFields: [FieldRef(fieldName: "word")],
        xpValue: 0.5
    )

    public static let vocabCompose = CardTemplateDefinition(
        id: vocabComposeID,
        entryTypeID: BuiltInEntryTypes.vocabularyID,
        name: "Use in a Sentence",
        promptSlots: [
            Slot(fieldName: "word", modality: .text),
            Slot(fieldName: "definition", modality: .text)
        ],
        responseMode: .compose,
        evaluatorConfig: EvaluatorConfig(evaluatorChain: [.llmUsage]),
        targetFields: [FieldRef(fieldName: "word")],
        xpValue: 1.0
    )

    // MARK: - Math Fact templates

    public static let mathHandwriteID = "builtin-math-handwrite"

    public static let mathHandwrite = CardTemplateDefinition(
        id: mathHandwriteID,
        entryTypeID: BuiltInEntryTypes.mathFactID,
        name: "Handwrite the Answer",
        promptSlots: [
            Slot(fieldName: "problem", modality: .text)
        ],
        responseMode: .handwrite,
        evaluatorConfig: EvaluatorConfig(evaluatorChain: [.ocrMatch, .numericMatch]),
        targetFields: [FieldRef(fieldName: "answer")],
        xpValue: 0.5
    )

    public static let all: [CardTemplateDefinition] = [
        vocabRecall, vocabHandwrite, vocabSpeak, vocabCompose, mathHandwrite
    ]
}
