import Core
import Foundation
import Testing

@Suite("Core")
struct CoreTests {
    private func assertSendable<T: Sendable>(_: T.Type) {}

    // MARK: - FieldType

    @Test func fieldTypeRawValueRoundTrips() {
        for fieldType in FieldType.allCases {
            let raw = fieldType.rawValue
            #expect(FieldType(rawValue: raw) == fieldType)
        }
    }

    // MARK: - ResponseMode

    @Test func responseModeRawValueRoundTrips() {
        for mode in ResponseMode.allCases {
            let raw = mode.rawValue
            #expect(ResponseMode(rawValue: raw) == mode)
        }
    }

    // MARK: - DifficultyLevel

    @Test func difficultyLevelOrdering() {
        #expect(DifficultyLevel.recognition < .cuedRecall)
        #expect(DifficultyLevel.cuedRecall < .freeRecall)
        #expect(DifficultyLevel.freeRecall < .productiveUse)
    }

    @Test func difficultyLevelPromotion() {
        #expect(DifficultyLevel.recognition.promoted == .cuedRecall)
        #expect(DifficultyLevel.cuedRecall.promoted == .freeRecall)
        #expect(DifficultyLevel.freeRecall.promoted == .productiveUse)
        #expect(DifficultyLevel.productiveUse.promoted == .productiveUse) // ceiling
    }

    @Test func difficultyLevelDemotion() {
        #expect(DifficultyLevel.productiveUse.demoted == .freeRecall)
        #expect(DifficultyLevel.freeRecall.demoted == .cuedRecall)
        #expect(DifficultyLevel.cuedRecall.demoted == .recognition)
        #expect(DifficultyLevel.recognition.demoted == .recognition) // floor
    }

    @Test func difficultyLevelPreferredResponseMode() {
        #expect(DifficultyLevel.recognition.preferredResponseMode == .select)
        #expect(DifficultyLevel.cuedRecall.preferredResponseMode == .type)
        #expect(DifficultyLevel.freeRecall.preferredResponseMode == .handwrite)
        #expect(DifficultyLevel.productiveUse.preferredResponseMode == .compose)
    }

    // MARK: - DayType

    @Test func dayTypeRawValueRoundTrips() {
        for dayType in DayType.allCases {
            #expect(DayType(rawValue: dayType.rawValue) == dayType)
        }
    }

    // MARK: - Grade

    @Test func gradeClampingScore() {
        let over = Grade(correct: true, score: 1.5)
        #expect(over.score == 1.0)

        let under = Grade(correct: false, score: -0.3)
        #expect(under.score == 0.0)

        let normal = Grade(correct: true, score: 0.75)
        #expect(normal.score == 0.75)
    }

    @Test func gradeClampingConfidence() {
        let over = Grade(correct: true, score: 1.0, confidence: 2.0)
        #expect(over.confidence == 1.0)

        let under = Grade(correct: true, score: 1.0, confidence: -1.0)
        #expect(under.confidence == 0.0)
    }

    // MARK: - Rating

    @Test func ratingOrdering() {
        #expect(Rating.again < .hard)
        #expect(Rating.hard < .good)
        #expect(Rating.good < .easy)
    }

    @Test func ratingFromScore() {
        #expect(Rating.from(score: 0.0) == .again)
        #expect(Rating.from(score: 0.2) == .again)
        #expect(Rating.from(score: 0.3) == .hard)
        #expect(Rating.from(score: 0.5) == .hard)
        #expect(Rating.from(score: 0.6) == .good)
        #expect(Rating.from(score: 0.8) == .good)
        #expect(Rating.from(score: 0.9) == .easy)
        #expect(Rating.from(score: 1.0) == .easy)
    }

    @Test func ratingRawValueRoundTrips() {
        for rating in Rating.allCases {
            #expect(Rating(rawValue: rating.rawValue) == rating)
        }
    }

    // MARK: - CardPhase

    @Test func cardPhaseRawValueRoundTrips() {
        for phase in CardPhase.allCases {
            #expect(CardPhase(rawValue: phase.rawValue) == phase)
        }
    }

    // MARK: - EntryTypeDefinition & CardTemplateDefinition

    @Test func builtInEntryTypesAreDistinct() {
        #expect(BuiltInEntryTypes.vocabulary.id != BuiltInEntryTypes.mathFact.id)
        #expect(BuiltInEntryTypes.vocabulary.name == "Vocabulary")
        #expect(BuiltInEntryTypes.mathFact.name == "Math Fact")
        #expect(BuiltInEntryTypes.readingComprehension.name == "Reading Comprehension")
        #expect(BuiltInEntryTypes.mathWordProblem.name == "Math Word Problem")
    }

    @Test func builtInCardTemplatesReferenceCorrectEntryTypes() {
        for template in BuiltInCardTemplates.all {
            let validEntryTypeIDs = BuiltInEntryTypes.all.map(\.id)
            #expect(validEntryTypeIDs.contains(template.entryTypeID))
        }
    }

    @Test func builtInCardTemplateXPValues() {
        #expect(BuiltInCardTemplates.vocabRecall.xpValue == 0.25)
        #expect(BuiltInCardTemplates.vocabHandwrite.xpValue == 0.5)
        #expect(BuiltInCardTemplates.vocabSpeak.xpValue == 0.5)
        #expect(BuiltInCardTemplates.vocabCompose.xpValue == 1.0)
        #expect(BuiltInCardTemplates.mathHandwrite.xpValue == 0.5)
    }

    // MARK: - EvaluatorType

    @Test func evaluatorTypeRawValueRoundTrips() {
        for type in EvaluatorType.allCases {
            #expect(EvaluatorType(rawValue: type.rawValue) == type)
        }
    }

    // MARK: - GenerationMethod

    @Test func generationMethodRawValueRoundTrips() {
        for method in GenerationMethod.allCases {
            #expect(GenerationMethod(rawValue: method.rawValue) == method)
        }
    }

    // MARK: - FieldValue

    @Test func fieldValueRoundTripsThroughCodable() throws {
        let values: [FieldValue] = [
            .text("hello"),
            .passage("Longer reading passage"),
            .richText("**hello**"),
            .audioFile(path: "/tmp/audio.m4a"),
            .audioPassageFile(path: "/tmp/passage.m4a"),
            .imageFile(path: "/tmp/image.png"),
            .number(56),
            .list(["a", "b"]),
            .option("verb")
        ]

        let data = try JSONEncoder().encode(values)
        let decoded = try JSONDecoder().decode([FieldValue].self, from: data)

        #expect(decoded == values)
    }

    @Test func fieldValueDisplayTextIsExplicit() {
        #expect(FieldValue.text("hello").displayText == "hello")
        #expect(FieldValue.passage("Longer reading passage").displayText == "Longer reading passage")
        #expect(FieldValue.number(56).displayText == "56")
        #expect(FieldValue.list(["a", "b"]).displayText == "a, b")
    }

    // MARK: - UserResponse

    @Test func userResponseRoundTripsThroughCodable() throws {
        let responses: [UserResponse] = [
            .recall(correct: true),
            .selection("choice-a"),
            .text("hello"),
            .handwriting(imageFilePath: "/tmp/answer.png"),
            .handwritingWithWork(workImageFilePath: "/tmp/work.png", answerText: "56"),
            .speech(audioFilePath: "/tmp/reply.m4a"),
            .compositionText("I used the word correctly."),
            .compositionSpeech(audioFilePath: "/tmp/compose.m4a")
        ]

        let data = try JSONEncoder().encode(responses)
        let decoded = try JSONDecoder().decode([UserResponse].self, from: data)

        #expect(decoded == responses)
    }

    @Test func userResponseMapsToExplicitResponseModes() {
        #expect(UserResponse.recall(correct: true).responseMode == .recall)
        #expect(UserResponse.selection("a").responseMode == .select)
        #expect(UserResponse.text("hello").responseMode == .type)
        #expect(UserResponse.handwriting(imageFilePath: "/tmp/answer.png").responseMode == .handwrite)
        #expect(
            UserResponse.handwritingWithWork(workImageFilePath: "/tmp/work.png", answerText: "56")
                .responseMode == .handwriteWithWork
        )
        #expect(UserResponse.speech(audioFilePath: "/tmp/reply.m4a").responseMode == .speak)
        #expect(UserResponse.compositionText("hello").responseMode == .compose)
        #expect(UserResponse.compositionSpeech(audioFilePath: "/tmp/compose.m4a").responseMode == .compose)
    }

    // MARK: - Sendable

    @Test func publicDomainTypesAreSendable() {
        assertSendable(FieldType.self)
        assertSendable(FieldValue.self)
        assertSendable(ResponseMode.self)
        assertSendable(UserResponse.self)
        assertSendable(DifficultyLevel.self)
        assertSendable(DayType.self)
        assertSendable(Grade.self)
        assertSendable(Rating.self)
        assertSendable(CardState.self)
        assertSendable(CardPhase.self)
        assertSendable(SchedulingOutput.self)
        assertSendable(EntryTypeDefinition.self)
        assertSendable(FieldDefinition.self)
        assertSendable(GenerationHint.self)
        assertSendable(GenerationMethod.self)
        assertSendable(CardTemplateDefinition.self)
        assertSendable(Slot.self)
        assertSendable(SlotModality.self)
        assertSendable(FieldRef.self)
        assertSendable(EvaluatorConfig.self)
        assertSendable(EvaluatorType.self)
        assertSendable(EvaluationContext.self)
        assertSendable(TextRecognitionResult.self)
        assertSendable(SpeechTranscriptionResult.self)
        assertSendable(EvaluatorError.self)
        assertSendable(AIProviderError.self)
    }
}
