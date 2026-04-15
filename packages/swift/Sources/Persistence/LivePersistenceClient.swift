import Core
import Foundation
import Models
import SwiftData

/// Actor-isolated database access. Owns its own `ModelContext`.
@ModelActor
public actor PersistenceActor {
    private func model<T: PersistentModel>(for id: PersistentIdentifier, as _: T.Type = T.self) -> T? {
        modelContext.model(for: id) as? T
    }

    // MARK: - Decks

    public func fetchDecks() throws -> [DeckModel] {
        let descriptor = FetchDescriptor<DeckModel>(
            sortBy: [SortDescriptor(\.createdAt, order: .reverse)]
        )
        return try modelContext.fetch(descriptor)
    }

    public func fetchDeck(_ id: PersistentIdentifier) -> DeckModel? {
        model(for: id)
    }

    @discardableResult
    public func createDeck(name: String, description: String) throws -> DeckModel {
        let entryType = try resolveEntryType(from: BuiltInEntryTypes.vocabulary)
        let cardTemplates = try resolveCardTemplates(
            from: [
                BuiltInCardTemplates.vocabRecall,
                BuiltInCardTemplates.vocabHandwrite,
                BuiltInCardTemplates.vocabSpeak,
                BuiltInCardTemplates.vocabCompose
            ],
            entryType: entryType
        )

        let deck = DeckModel(name: name, deckDescription: description)
        deck.entryType = entryType
        deck.cardTemplates = cardTemplates
        modelContext.insert(deck)
        try modelContext.save()
        return deck
    }

    /// Create a deck and return its PersistentIdentifier (Sendable-safe).
    public func createDeckReturningID(name: String, description: String) throws -> PersistentIdentifier {
        let deck = try createDeck(name: name, description: description)
        return deck.persistentModelID
    }

    // MARK: - Entries

    public func fetchEntries(deckID: PersistentIdentifier) -> [EntryModel] {
        guard let deck: DeckModel = model(for: deckID) else { return [] }
        return deck.entries.sorted { $0.createdAt > $1.createdAt }
    }

    @discardableResult
    public func createEntry(
        deckID: PersistentIdentifier,
        entryTypeID: PersistentIdentifier,
        fieldValues: [String: FieldValue]
    ) throws -> EntryModel {
        guard let deck: DeckModel = model(for: deckID),
              let entryType: EntryTypeModel = model(for: entryTypeID)
        else {
            throw PersistenceError.notFound
        }
        let entry = EntryModel()
        try entry.setFieldValues(fieldValues)
        entry.entryType = entryType
        entry.deck = deck
        modelContext.insert(entry)

        let startLevel = try fetchPreferences().startingDifficultyLevel
        for template in templates(for: deck, entryType: entryType) {
            let card = CardModel(difficultyLevelRaw: startLevel)
            card.entry = entry
            card.template = template
            modelContext.insert(card)
        }

        try modelContext.save()
        return entry
    }

    /// Create an entry without returning the model (Sendable-safe for actor boundary crossing).
    public func createEntryVoid(
        deckID: PersistentIdentifier,
        entryTypeID: PersistentIdentifier,
        fieldValues: [String: FieldValue]
    ) throws {
        _ = try createEntry(deckID: deckID, entryTypeID: entryTypeID, fieldValues: fieldValues)
    }

    public func deleteEntry(_ id: PersistentIdentifier) throws {
        guard let entry: EntryModel = model(for: id) else { return }
        modelContext.delete(entry)
        try modelContext.save()
    }

    // MARK: - Cards

    public func updateCardState(_ id: PersistentIdentifier, newState: CardState) throws {
        guard let card: CardModel = model(for: id) else {
            throw PersistenceError.notFound
        }
        card.setCardState(newState)
        try modelContext.save()
    }

    // MARK: - Reviews

    public func recordReview(
        cardID: PersistentIdentifier,
        review: ReviewModel,
        newState: CardState,
        newScaffoldingState: ScaffoldingState? = nil
    ) throws {
        guard let card: CardModel = model(for: cardID) else {
            throw PersistenceError.notFound
        }
        review.card = card
        card.setCardState(newState)
        if let scaffolding = newScaffoldingState {
            card.setDifficultyLevel(scaffolding.difficultyLevel)
            card.consecutiveSuccesses = scaffolding.consecutiveSuccesses
            card.consecutiveFailures = scaffolding.consecutiveFailures
        }
        modelContext.insert(review)
        try modelContext.save()
    }

    public func fetchDecodedReviewResponses(cardID: PersistentIdentifier) throws -> [UserResponse] {
        guard let card: CardModel = model(for: cardID) else {
            throw PersistenceError.notFound
        }
        return try card.reviews.map { try $0.decodedUserResponse() }
    }

    // MARK: - User Profile

    public func fetchOrCreateProfile() throws -> UserProfileModel {
        let descriptor = FetchDescriptor<UserProfileModel>()
        let profiles = try modelContext.fetch(descriptor)
        if let existing = profiles.first { return existing }
        let profile = UserProfileModel()
        modelContext.insert(profile)
        try modelContext.save()
        return profile
    }

    /// Sendable snapshot of a user profile.
    public func fetchProfileSnapshot() throws -> ProfileSnapshot {
        let profile = try fetchOrCreateProfile()
        return ProfileSnapshot(
            dailyXPGoal: profile.dailyXPGoal
        )
    }

    // MARK: - Day Records

    public func fetchDayRecord(dateString: String) throws -> DayRecordModel? {
        var descriptor = FetchDescriptor<DayRecordModel>(
            predicate: #Predicate { $0.dateString == dateString }
        )
        descriptor.fetchLimit = 1
        return try modelContext.fetch(descriptor).first
    }

    @discardableResult
    public func upsertDayRecord(
        dateString: String,
        dayType: DayType? = nil,
        xpEarned: Double? = nil,
        goalMet: Bool? = nil,
        cardsReviewed: Int? = nil,
        sessionCount: Int? = nil
    ) throws -> DayRecordModel {
        var descriptor = FetchDescriptor<DayRecordModel>(
            predicate: #Predicate { $0.dateString == dateString }
        )
        descriptor.fetchLimit = 1
        let existing = try modelContext.fetch(descriptor).first

        if let record = existing {
            if let dayType { record.setDayType(dayType) }
            if let xpEarned { record.xpEarned = xpEarned }
            if let goalMet { record.goalMet = goalMet }
            if let cardsReviewed { record.cardsReviewed = cardsReviewed }
            if let sessionCount { record.sessionCount = sessionCount }
            try modelContext.save()
            return record
        } else {
            let record = DayRecordModel(
                dateString: dateString,
                dayTypeRaw: (dayType ?? .goal).rawValue,
                xpEarned: xpEarned ?? 0,
                goalMet: goalMet ?? false,
                cardsReviewed: cardsReviewed ?? 0,
                sessionCount: sessionCount ?? 0
            )
            modelContext.insert(record)
            try modelContext.save()
            return record
        }
    }

    public func upsertDayRecordVoid(
        dateString: String,
        dayType: DayType? = nil,
        xpEarned: Double? = nil,
        goalMet: Bool? = nil,
        cardsReviewed: Int? = nil,
        sessionCount: Int? = nil
    ) throws {
        _ = try upsertDayRecord(
            dateString: dateString,
            dayType: dayType,
            xpEarned: xpEarned,
            goalMet: goalMet,
            cardsReviewed: cardsReviewed,
            sessionCount: sessionCount
        )
    }

    public func fetchDayRecords(from startDate: String, to endDate: String) throws -> [DayRecordModel] {
        let descriptor = FetchDescriptor<DayRecordModel>(
            predicate: #Predicate { $0.dateString >= startDate && $0.dateString <= endDate },
            sortBy: [SortDescriptor(\.dateString)]
        )
        return try modelContext.fetch(descriptor)
    }

    public func fetchDayRecordSnapshots(from startDate: String, to endDate: String) throws -> [DayRecordSnapshot] {
        try fetchDayRecords(from: startDate, to: endDate).compactMap { record in
            guard let dayType = try? record.decodedDayType() else { return nil }
            return DayRecordSnapshot(
                dateString: record.dateString,
                dayType: dayType,
                goalMet: record.goalMet,
                xpEarned: record.xpEarned,
                repaired: record.repaired,
                cardsReviewed: record.cardsReviewed,
                sessionCount: record.sessionCount
            )
        }
    }

    // MARK: - Session Result Accumulation

    /// Accumulate a review session's results into today's DayRecord.
    /// Returns a snapshot indicating whether the daily goal was just met.
    public func accumulateSessionResult(
        dateString: String,
        xpEarned: Double,
        cardsReviewed: Int
    ) throws {
        let profile = try fetchOrCreateProfile()
        let dailyGoal = profile.dailyXPGoal

        let record = try upsertDayRecord(dateString: dateString)

        record.xpEarned += xpEarned
        record.cardsReviewed += cardsReviewed
        record.sessionCount += 1

        let nowMet = record.xpEarned >= Double(dailyGoal)
        record.goalMet = nowMet
        try modelContext.save()
    }

    /// Fetch daily progress data for the home screen.
    public func fetchDailyProgress(todayDateString: String) throws -> DailyProgress {
        let profile = try fetchOrCreateProfile()
        let dailyGoal = profile.dailyXPGoal

        // Fetch today's record
        let todayRecord = try fetchDayRecord(dateString: todayDateString)
        let todayXP = todayRecord?.xpEarned ?? 0
        let goalMet = todayRecord?.goalMet ?? false

        // Fetch last 400 days for streak computation
        let startDate = dateStringByAdding(days: -400, to: todayDateString)
        let snapshots = try fetchDayRecordSnapshots(from: startDate, to: todayDateString)

        let streak = computeStreak(dayRecords: snapshots, today: todayDateString)

        return DailyProgress(
            todayXP: todayXP,
            dailyGoal: dailyGoal,
            streak: streak,
            goalMet: goalMet,
            todayDateString: todayDateString
        )
    }

    /// Fetch week of DayStatus for the calendar view.
    public func fetchWeekStatuses(centerDate: String) throws -> [DayStatus] {
        let startDate = dateStringByAdding(days: -3, to: centerDate)
        let endDate = dateStringByAdding(days: 3, to: centerDate)
        let records = try fetchDayRecords(from: startDate, to: endDate)
        let lookup = Dictionary(
            records.map { ($0.dateString, $0) },
            uniquingKeysWith: { first, _ in first }
        )

        return (-3...3).map { offset in
            let date = dateStringByAdding(days: offset, to: centerDate)
            let record = lookup[date]
            let dayType = (try? record?.decodedDayType()) ?? .rest
            return DayStatus(
                dateString: date,
                dayType: record != nil ? dayType : (offset > 0 ? .goal : .rest),
                goalMet: record?.goalMet ?? false,
                xpEarned: record?.xpEarned ?? 0,
                isToday: offset == 0,
                isFuture: offset > 0
            )
        }
    }

    /// Check repair eligibility using data within the actor.
    public func fetchRepairEligibility(todayDateString: String, dailyGoal: Int) throws -> RepairEligibility {
        let startDate = dateStringByAdding(days: -30, to: todayDateString)
        let snapshots = try fetchDayRecordSnapshots(from: startDate, to: todayDateString)
        return checkRepairEligibility(
            dayRecords: snapshots,
            today: todayDateString,
            dailyGoal: dailyGoal
        )
    }

    /// Toggle a day's type (for freeze day management).
    public func toggleDayType(dateString: String, dayType: DayType) throws -> FreezeDayResult {
        if dayType == .freeze {
            let startDate = dateStringByAdding(days: -15, to: dateString)
            let endDate = dateStringByAdding(days: 14, to: dateString)
            let snapshots = try fetchDayRecordSnapshots(from: startDate, to: endDate)
            let validation = canSetFreezeDay(dateString: dateString, dayRecords: snapshots)
            guard validation == .allowed else {
                return validation
            }
        }

        _ = try upsertDayRecord(dateString: dateString, dayType: dayType)
        return .allowed
    }

    /// Repair a broken streak by marking a missed day as met.
    public func repairStreak(missedDateString: String) throws {
        let record = try upsertDayRecord(dateString: missedDateString)
        record.goalMet = true
        record.repaired = true
        try modelContext.save()
    }

    // MARK: - Deck Stats

    /// Compute per-deck learning analytics over the last `days` days.
    public func fetchDeckStats(deckID: PersistentIdentifier, days: Int = 30) throws -> DeckStatsSnapshot {
        guard let deck: DeckModel = model(for: deckID) else {
            return DeckStatsSnapshot(
                dueToday: 0, dueThisWeek: 0, retentionRate: 0,
                templateAccuracy: [], reviewHistory: []
            )
        }

        let now = Date.now
        let allCards = deck.entries.flatMap(\.cards)

        // Due counts
        let dueToday = allCards.filter { $0.nextDue <= now }.count
        let oneWeek = now.addingTimeInterval(7 * 24 * 3600)
        let dueThisWeek = allCards.filter { $0.nextDue <= oneWeek }.count

        // Collect reviews in the time window
        let cutoff = now.addingTimeInterval(-Double(days) * 24 * 3600)
        let recentReviews = allCards.flatMap(\.reviews).filter { $0.timestamp >= cutoff }

        // Retention rate
        let totalReviews = recentReviews.count
        let correctReviews = recentReviews.filter(\.gradeCorrect).count
        let retentionRate = totalReviews > 0 ? Double(correctReviews) / Double(totalReviews) : 0

        // Accuracy by template
        var templateBuckets: [String: (correct: Int, total: Int)] = [:]
        for review in recentReviews {
            let templateName = review.card?.template?.name ?? "Unknown"
            var bucket = templateBuckets[templateName, default: (0, 0)]
            bucket.total += 1
            if review.gradeCorrect { bucket.correct += 1 }
            templateBuckets[templateName] = bucket
        }
        let templateAccuracy = templateBuckets
            .map { bucket in
                let rate = bucket.value.total > 0
                    ? Double(bucket.value.correct) / Double(bucket.value.total)
                    : 0
                return TemplateAccuracy(templateName: bucket.key, rate: rate)
            }
            .sorted { $0.rate < $1.rate }

        // Review history by day across the requested window.
        let historyDays = max(days, 0)
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.timeZone = .current

        var reviewHistory: [DayReviewCount] = []
        for offset in (0..<historyDays).reversed() {
            let date = now.addingTimeInterval(-Double(offset) * 24 * 3600)
            let dateStr = formatter.string(from: date)
            let count = recentReviews.filter { formatter.string(from: $0.timestamp) == dateStr }.count
            reviewHistory.append(DayReviewCount(dateString: dateStr, count: count))
        }

        return DeckStatsSnapshot(
            dueToday: dueToday,
            dueThisWeek: dueThisWeek,
            retentionRate: retentionRate,
            templateAccuracy: templateAccuracy,
            reviewHistory: reviewHistory
        )
    }

    /// Find the earliest next-due date among all cards in a deck.
    public func fetchNextDueDate(deckID: PersistentIdentifier) -> Date? {
        guard let deck: DeckModel = model(for: deckID) else { return nil }
        return deck.entries
            .flatMap(\.cards)
            .map(\.nextDue)
            .min()
    }

    // MARK: - User Preferences

    /// Fetch user preferences from the profile, returning defaults if none are stored.
    public func fetchPreferences() throws -> UserPreferences {
        let profile = try fetchOrCreateProfile()
        guard let json = profile.preferencesJSON else {
            return UserPreferences()
        }
        guard let data = json.data(using: .utf8) else {
            throw PersistenceError.invalidPreferencesData("Stored settings are unreadable.")
        }
        do {
            return try JSONDecoder().decode(UserPreferences.self, from: data)
        } catch {
            throw PersistenceError.invalidPreferencesData(
                "Saved settings are corrupted. Open Settings to restore defaults."
            )
        }
    }

    /// Persist user preferences and sync dailyXPGoal to the profile field.
    public func updatePreferences(_ prefs: UserPreferences) throws {
        let profile = try fetchOrCreateProfile()
        let data = try JSONEncoder().encode(prefs)
        profile.preferencesJSON = String(data: data, encoding: .utf8)
        profile.dailyXPGoal = prefs.dailyXPGoal
        try modelContext.save()
    }

    // MARK: - Deck mutations

    public func updateDeck(
        _ id: PersistentIdentifier,
        name: String,
        description: String,
        sessionCardLimit: Int? = nil,
        scaffoldingEnabled: Bool? = nil
    ) throws {
        guard let deck: DeckModel = model(for: id) else {
            throw PersistenceError.notFound
        }
        deck.name = name
        deck.deckDescription = description
        if let limit = sessionCardLimit { deck.sessionCardLimit = limit }
        if let enabled = scaffoldingEnabled { deck.scaffoldingEnabled = enabled }
        deck.modifiedAt = .now
        try modelContext.save()
    }

    // MARK: - Import helpers

    /// Find a deck by its stable external ID (from the authoring system).
    public func fetchDeckByStableID(_ stableID: String) throws -> DeckModel? {
        var descriptor = FetchDescriptor<DeckModel>(
            predicate: #Predicate { $0.stableID == stableID }
        )
        descriptor.fetchLimit = 1
        return try modelContext.fetch(descriptor).first
    }

    /// Find an entry type by its definition ID.
    public func fetchEntryType(definitionID: String) throws -> EntryTypeModel? {
        var descriptor = FetchDescriptor<EntryTypeModel>(
            predicate: #Predicate { $0.definitionID == definitionID }
        )
        descriptor.fetchLimit = 1
        return try modelContext.fetch(descriptor).first
    }

    /// Find a card template by its definition ID.
    public func fetchCardTemplate(definitionID: String) throws -> CardTemplateModel? {
        var descriptor = FetchDescriptor<CardTemplateModel>(
            predicate: #Predicate { $0.definitionID == definitionID }
        )
        descriptor.fetchLimit = 1
        return try modelContext.fetch(descriptor).first
    }

    /// Find entries in a deck by their stable external IDs.
    /// Returns a dictionary mapping stableID → EntryModel.
    public func fetchEntriesByStableIDs(
        deckID: PersistentIdentifier,
        stableIDs: Set<String>
    ) throws -> [String: EntryModel] {
        guard let deck: DeckModel = model(for: deckID) else { return [:] }
        var result: [String: EntryModel] = [:]
        for entry in deck.entries {
            if let sid = entry.stableID, stableIDs.contains(sid) {
                result[sid] = entry
            }
        }
        return result
    }

    /// Create an entry with a stable external ID from an import payload.
    /// Automatically generates CardModels from the entry type's templates.
    @discardableResult
    public func createImportedEntry(
        deck: DeckModel,
        entryType: EntryTypeModel,
        stableID: String,
        fieldValues: [String: FieldValue],
        tags: [String]
    ) throws -> EntryModel {
        let entry = EntryModel(stableID: stableID, tags: tags)
        try entry.setFieldValues(fieldValues)
        entry.entryType = entryType
        entry.deck = deck
        modelContext.insert(entry)

        let startLevel = try fetchPreferences().startingDifficultyLevel
        for template in templates(for: deck, entryType: entryType) {
            let card = CardModel(difficultyLevelRaw: startLevel)
            card.entry = entry
            card.template = template
            modelContext.insert(card)
        }

        return entry
    }

    /// Check if a deck with the given stable ID exists.
    public func deckExistsByStableID(_ stableID: String) throws -> Bool {
        try fetchDeckByStableID(stableID) != nil
    }

    /// Check if an entry type with the given definition ID exists.
    public func entryTypeExists(definitionID: String) throws -> Bool {
        try fetchEntryType(definitionID: definitionID) != nil
    }

    /// Check if a card template with the given definition ID exists.
    public func cardTemplateExists(definitionID: String) throws -> Bool {
        try fetchCardTemplate(definitionID: definitionID) != nil
    }

    /// Fetch field values for an entry by its stableID within a deck.
    /// Returns nil if not found. Sendable-safe return type.
    public func fetchFieldValuesByStableID(
        deckID: PersistentIdentifier,
        stableID: String
    ) throws -> [String: FieldValue]? {
        guard let deck: DeckModel = model(for: deckID) else { return nil }
        guard let entry = deck.entries.first(where: { $0.stableID == stableID }) else { return nil }
        return try entry.decodedFieldValues()
    }

    /// Count entries with stable IDs in a deck.
    public func countEntriesWithStableIDs(
        deckID: PersistentIdentifier,
        stableIDs: Set<String>
    ) -> Int {
        guard let deck: DeckModel = model(for: deckID) else { return 0 }
        return deck.entries.filter { entry in
            guard let sid = entry.stableID else { return false }
            return stableIDs.contains(sid)
        }.count
    }

    /// Get entry type fields and template names for a deck, as Sendable data.
    /// Used by EntryAddFeature to avoid crossing actor boundary with non-Sendable models.
    public func fetchEntrySchemaForDeck(
        _ deckID: PersistentIdentifier
    ) throws -> EntrySchemaSnapshot? {
        guard let deck: DeckModel = model(for: deckID) else { return nil }

        // Compatibility for older decks created before deck-owned schema selection.
        guard let entryType = deck.entryType ?? deck.entries.first?.entryType else {
            return nil
        }

        let fields = try entryType.decodedFields()
        let templateNames = templates(for: deck, entryType: entryType).map(\.name)
        return EntrySchemaSnapshot(
            entryTypeID: entryType.persistentModelID,
            fields: fields,
            templateNames: templateNames
        )
    }

    // MARK: - Seeding

    public func isSeeded() throws -> Bool {
        let descriptor = FetchDescriptor<EntryTypeModel>()
        return try !modelContext.fetch(descriptor).isEmpty
    }

    private func resolveEntryType(from definition: EntryTypeDefinition) throws -> EntryTypeModel {
        if let existing = try fetchEntryType(definitionID: definition.id) {
            return existing
        }

        let entryType = try EntryTypeModel(from: definition)
        modelContext.insert(entryType)
        return entryType
    }

    private func resolveCardTemplates(
        from definitions: [CardTemplateDefinition],
        entryType: EntryTypeModel
    ) throws -> [CardTemplateModel] {
        try definitions.map { definition in
            if let existing = try fetchCardTemplate(definitionID: definition.id) {
                return existing
            }

            let template = try CardTemplateModel(from: definition, entryType: entryType)
            modelContext.insert(template)
            return template
        }
    }

    private func templates(
        for deck: DeckModel,
        entryType: EntryTypeModel
    ) -> [CardTemplateModel] {
        // Compatibility only for legacy decks that predate explicit deck schema/template ownership.
        if deck.entryType == nil && deck.cardTemplates.isEmpty {
            return entryType.cardTemplates
        }
        return deck.cardTemplates
    }
}

public enum PersistenceError: Error, Sendable, Equatable, LocalizedError {
    case notFound
    case invalidPreferencesData(String)

    public var errorDescription: String? {
        switch self {
        case .notFound:
            return "The requested item could not be found."
        case let .invalidPreferencesData(message):
            return message
        }
    }
}
