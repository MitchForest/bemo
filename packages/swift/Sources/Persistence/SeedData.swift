import Core
import Foundation
import Models
import SwiftData

extension PersistenceActor {

    /// Seed the database with built-in entry types, card templates, and a starter deck.
    /// No-op if data already exists.
    public func seedIfNeeded() throws {
        guard try !isSeeded() else { return }

        // 1. Create entry types
        let vocabType = try EntryTypeModel(from: BuiltInEntryTypes.vocabulary)
        let mathType = try EntryTypeModel(from: BuiltInEntryTypes.mathFact)
        modelContext.insert(vocabType)
        modelContext.insert(mathType)

        // 2. Create card templates
        let vocabTemplates = [
            BuiltInCardTemplates.vocabRecall,
            BuiltInCardTemplates.vocabHandwrite,
            BuiltInCardTemplates.vocabSpeak,
            BuiltInCardTemplates.vocabCompose
        ]
        var vocabTemplateModels: [CardTemplateModel] = []
        for def in vocabTemplates {
            let model = try CardTemplateModel(from: def, entryType: vocabType)
            modelContext.insert(model)
            vocabTemplateModels.append(model)
        }

        let mathTemplate = try CardTemplateModel(
            from: BuiltInCardTemplates.mathHandwrite,
            entryType: mathType
        )
        modelContext.insert(mathTemplate)

        // 3. Create vocabulary deck with 10 words
        let vocabDeck = DeckModel(
            name: "Starter Vocabulary",
            deckDescription: "10 common English words to get started."
        )
        vocabDeck.entryType = vocabType
        vocabDeck.cardTemplates = vocabTemplateModels
        modelContext.insert(vocabDeck)

        for word in SeedWords.vocabulary {
            let entry = EntryModel()
            try entry.setFieldValues(word)
            entry.entryType = vocabType
            entry.deck = vocabDeck
            modelContext.insert(entry)

            for template in vocabType.cardTemplates {
                let card = CardModel()
                card.entry = entry
                card.template = template
                modelContext.insert(card)
            }
        }

        // 4. Create math facts deck with 20 problems
        let mathDeck = DeckModel(name: "Times Tables", deckDescription: "Multiplication facts 2–9.")
        mathDeck.entryType = mathType
        mathDeck.cardTemplates = [mathTemplate]
        modelContext.insert(mathDeck)

        for fact in SeedWords.mathFacts {
            let entry = EntryModel()
            try entry.setFieldValues(fact)
            entry.entryType = mathType
            entry.deck = mathDeck
            modelContext.insert(entry)

            for template in mathType.cardTemplates {
                let card = CardModel()
                card.entry = entry
                card.template = template
                modelContext.insert(card)
            }
        }

        // 5. Create default user profile
        let profile = UserProfileModel()
        modelContext.insert(profile)

        try modelContext.save()
    }
}

// MARK: - Seed content

    private enum SeedWords {
        static let vocabulary: [[String: FieldValue]] = [
            [
                "word": .text("enormous"),
                "definition": .text("Extremely large in size or amount"),
                "exampleSentence": .text("The enormous whale surfaced beside the boat."),
                "partOfSpeech": .option("adjective")
            ],
            [
                "word": .text("reluctant"),
                "definition": .text("Unwilling and hesitant"),
                "exampleSentence": .text("She was reluctant to leave the party early."),
                "partOfSpeech": .option("adjective")
            ],
            [
                "word": .text("vivid"),
                "definition": .text("Producing strong, clear images in the mind"),
                "exampleSentence": .text("He painted a vivid picture of the sunset."),
                "partOfSpeech": .option("adjective")
            ],
            [
                "word": .text("persevere"),
                "definition": .text("To continue doing something despite difficulty"),
                "exampleSentence": .text("She persevered through months of training."),
                "partOfSpeech": .option("verb")
            ],
            [
                "word": .text("absurd"),
                "definition": .text("Wildly unreasonable or illogical"),
                "exampleSentence": .text("The idea of flying pigs is absurd."),
                "partOfSpeech": .option("adjective")
            ],
            [
                "word": .text("meander"),
                "definition": .text("To follow a winding course"),
                "exampleSentence": .text("The river meanders through the valley."),
                "partOfSpeech": .option("verb")
            ],
            [
                "word": .text("candid"),
                "definition": .text("Truthful and straightforward"),
                "exampleSentence": .text("I appreciate your candid feedback."),
                "partOfSpeech": .option("adjective")
            ],
            [
                "word": .text("diligent"),
                "definition": .text("Having or showing careful and persistent effort"),
                "exampleSentence": .text("The diligent student earned top marks."),
                "partOfSpeech": .option("adjective")
            ],
            [
                "word": .text("eloquent"),
                "definition": .text("Fluent or persuasive in speaking or writing"),
                "exampleSentence": .text("Her eloquent speech moved the audience."),
                "partOfSpeech": .option("adjective")
            ],
            [
                "word": .text("whimsical"),
                "definition": .text("Playfully quaint or fanciful"),
                "exampleSentence": .text("The garden had a whimsical charm."),
                "partOfSpeech": .option("adjective")
            ]
        ]

    static let mathFacts: [[String: FieldValue]] = [
        ["problem": .text("2 × 3"), "answer": .number(6), "operationType": .option("multiplication")],
        ["problem": .text("2 × 7"), "answer": .number(14), "operationType": .option("multiplication")],
        ["problem": .text("3 × 4"), "answer": .number(12), "operationType": .option("multiplication")],
        ["problem": .text("3 × 8"), "answer": .number(24), "operationType": .option("multiplication")],
        ["problem": .text("4 × 5"), "answer": .number(20), "operationType": .option("multiplication")],
        ["problem": .text("4 × 9"), "answer": .number(36), "operationType": .option("multiplication")],
        ["problem": .text("5 × 6"), "answer": .number(30), "operationType": .option("multiplication")],
        ["problem": .text("5 × 8"), "answer": .number(40), "operationType": .option("multiplication")],
        ["problem": .text("6 × 7"), "answer": .number(42), "operationType": .option("multiplication")],
        ["problem": .text("6 × 9"), "answer": .number(54), "operationType": .option("multiplication")],
        ["problem": .text("7 × 8"), "answer": .number(56), "operationType": .option("multiplication")],
        ["problem": .text("7 × 9"), "answer": .number(63), "operationType": .option("multiplication")],
        ["problem": .text("8 × 9"), "answer": .number(72), "operationType": .option("multiplication")],
        ["problem": .text("3 × 6"), "answer": .number(18), "operationType": .option("multiplication")],
        ["problem": .text("4 × 7"), "answer": .number(28), "operationType": .option("multiplication")],
        ["problem": .text("5 × 9"), "answer": .number(45), "operationType": .option("multiplication")],
        ["problem": .text("6 × 8"), "answer": .number(48), "operationType": .option("multiplication")],
        ["problem": .text("2 × 9"), "answer": .number(18), "operationType": .option("multiplication")],
        ["problem": .text("3 × 7"), "answer": .number(21), "operationType": .option("multiplication")],
        ["problem": .text("4 × 8"), "answer": .number(32), "operationType": .option("multiplication")]
    ]
}
