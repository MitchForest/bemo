import Core
import Foundation
import Models
import SwiftData

/// A Sendable snapshot of a deck for use across actor boundaries.
public struct DeckSummary: Sendable, Equatable, Identifiable {
    public var id: PersistentIdentifier
    public var name: String
    public var description: String
    public var entryCount: Int
    public var cardCount: Int
    public var dueCount: Int

    public init(from deck: DeckModel, now: Date = .now) {
        self.id = deck.persistentModelID
        self.name = deck.name
        self.description = deck.deckDescription
        let allCards = deck.entries.flatMap(\.cards)
        self.entryCount = deck.entries.count
        self.cardCount = allCards.count
        self.dueCount = allCards.filter { $0.nextDue <= now }.count
    }
}

/// A Sendable snapshot of an entry for use across actor boundaries.
public struct EntrySummary: Sendable, Equatable, Identifiable {
    public var id: PersistentIdentifier
    public var title: String
    public var subtitle: String
    public var cardCount: Int

    public init(from entry: EntryModel) throws {
        self.id = entry.persistentModelID
        let fieldValues = try entry.decodedFieldValues()
        let orderedFieldNames = if let entryType = entry.entryType {
            try entryType.decodedFields().map(\.name)
        } else {
            fieldValues.keys.sorted()
        }
        let previewValues = try orderedFieldNames
            .compactMap { try entry.displayValue(for: $0) }
            .filter { !$0.isEmpty }

        self.title = previewValues.first ?? "Untitled"
        self.subtitle = previewValues.dropFirst().first ?? ""
        self.cardCount = entry.cards.count
    }
}

/// Sendable snapshot of a deck detail for crossing actor boundaries.
public struct DeckDetailSummary: Sendable, Equatable {
    public var name: String
    public var description: String
    public var entryCount: Int
    public var cardCount: Int
    public var dueCount: Int
    public var entries: [EntrySummary]

    public init(from deck: DeckModel, now: Date = .now) throws {
        let allCards = deck.entries.flatMap(\.cards)
        self.name = deck.name
        self.description = deck.deckDescription
        self.entryCount = deck.entries.count
        self.cardCount = allCards.count
        self.dueCount = allCards.filter { $0.nextDue <= now }.count
        self.entries = try deck.entries
            .sorted { $0.createdAt > $1.createdAt }
            .map { try EntrySummary(from: $0) }
    }
}

/// Sendable snapshot of an entry type schema for crossing actor boundaries.
public struct EntrySchemaSnapshot: Sendable, Equatable {
    public var entryTypeID: PersistentIdentifier
    public var fields: [FieldDefinition]
    public var templateNames: [String]

    public init(entryTypeID: PersistentIdentifier, fields: [FieldDefinition], templateNames: [String]) {
        self.entryTypeID = entryTypeID
        self.fields = fields
        self.templateNames = templateNames
    }
}

// MARK: - Deck Stats

/// Per-deck learning analytics snapshot.
public struct DeckStatsSnapshot: Sendable, Equatable {
    public var dueToday: Int
    public var dueThisWeek: Int
    /// Fraction of reviews graded correct over the requested time window (0.0–1.0).
    public var retentionRate: Double
    public var templateAccuracy: [TemplateAccuracy]
    /// One entry per day for the requested time window.
    public var reviewHistory: [DayReviewCount]

    public init(
        dueToday: Int,
        dueThisWeek: Int,
        retentionRate: Double,
        templateAccuracy: [TemplateAccuracy],
        reviewHistory: [DayReviewCount]
    ) {
        self.dueToday = dueToday
        self.dueThisWeek = dueThisWeek
        self.retentionRate = retentionRate
        self.templateAccuracy = templateAccuracy
        self.reviewHistory = reviewHistory
    }
}

/// Accuracy for a single card template within a deck.
public struct TemplateAccuracy: Sendable, Equatable, Identifiable {
    public var id: String { templateName }
    public var templateName: String
    public var rate: Double

    public init(templateName: String, rate: Double) {
        self.templateName = templateName
        self.rate = rate
    }
}

/// Review count for a single day, used for history display.
public struct DayReviewCount: Sendable, Equatable, Identifiable {
    public var id: String { dateString }
    public var dateString: String
    public var count: Int

    public init(dateString: String, count: Int) {
        self.dateString = dateString
        self.count = count
    }
}

/// Sendable snapshot of a user profile for crossing actor boundaries.
public struct ProfileSnapshot: Sendable, Equatable {
    public var dailyXPGoal: Int

    public init(dailyXPGoal: Int) {
        self.dailyXPGoal = dailyXPGoal
    }
}

extension PersistenceActor {
    /// Fetch all decks as Sendable summaries.
    public func fetchDeckSummaries() throws -> [DeckSummary] {
        try fetchDecks().map { DeckSummary(from: $0) }
    }

    /// Fetch detail for a single deck as a Sendable summary.
    public func fetchDeckDetail(id: PersistentIdentifier) throws -> DeckDetailSummary? {
        guard let deck = fetchDeck(id) else { return nil }
        return try DeckDetailSummary(from: deck)
    }

    public func fetchEntrySummaries(deckID: PersistentIdentifier) throws -> [EntrySummary] {
        try fetchEntries(deckID: deckID).map { try EntrySummary(from: $0) }
    }
}
