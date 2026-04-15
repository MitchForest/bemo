// Persistence — SwiftData context management and repositories.
// Depends on Core for protocols, Models for @Model types.
//
// PersistenceClient:      Struct with async closures for all data operations.
// LivePersistenceClient:  Backed by real SwiftData ModelContainer.
// TestPersistenceClient:  Returns defaults; override closures in tests.
// ModelContainerSetup:    Schema and container factory.
