import Models
import SwiftData

/// Creates and configures the shared `ModelContainer` for the app.
public enum ModelContainerSetup {
    /// The schema including all app model types.
    public static let schema = Schema([
        EntryTypeModel.self,
        CardTemplateModel.self,
        DeckModel.self,
        EntryModel.self,
        CardModel.self,
        ReviewModel.self,
        UserProfileModel.self,
        DayRecordModel.self
    ])

    /// Create the default on-disk container.
    public static func makeContainer() throws -> ModelContainer {
        let config = ModelConfiguration(schema: schema)
        return try ModelContainer(for: schema, configurations: [config])
    }

    /// Create an in-memory container for previews and tests.
    public static func makeInMemoryContainer() throws -> ModelContainer {
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        return try ModelContainer(for: schema, configurations: [config])
    }
}
