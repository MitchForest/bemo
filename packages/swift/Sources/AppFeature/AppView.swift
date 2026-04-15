import ComposableArchitecture
import Core
import Foundation
import SharedUI
import SwiftUI
import UniformTypeIdentifiers

// periphery:ignore
public struct AppView: View {
    @Bindable var store: StoreOf<AppFeature>

    public init(store: StoreOf<AppFeature>) {
        self.store = store
    }

    public var body: some View {
        NavigationStack(path: $store.scope(state: \.path, action: \.path)) {
            Group {
                if store.isSeeding {
                    VStack(spacing: AppSpacing.md) {
                        ProgressView()
                        Text("Setting up…")
                            .font(AppFont.body)
                            .foregroundStyle(AppColor.textSecondary)
                    }
                } else if let seedingError = store.seedingError {
                    ContentCard {
                        VStack(alignment: .leading, spacing: AppSpacing.xs) {
                            Text("Couldn't Set Up Bemo")
                                .font(AppFont.headline)
                                .foregroundStyle(AppColor.textPrimary)
                            Text(seedingError)
                                .font(AppFont.body)
                                .foregroundStyle(AppColor.textSecondary)
                        }
                    }
                    .padding(.horizontal, AppSpacing.screenPadding)
                } else {
                    HomeView(store: store)
                }
            }
            .navigationTitle("Bemo")
            .toolbar {
                if store.seedingError == nil {
                    ToolbarItemGroup(placement: .primaryAction) {
                        Button {
                            store.send(.deckList(.importDeck(.importTapped)))
                        } label: {
                            Image(systemName: "square.and.arrow.down")
                        }

                        Button {
                            store.send(.settingsTapped)
                        } label: {
                            Image(systemName: "gearshape")
                        }

                        Button {
                            store.send(.deckList(.createDeckTapped))
                        } label: {
                            Image(systemName: "plus")
                        }
                    }
                }
            }
        } destination: { store in
            switch store.case {
            case let .deckDetail(store):
                DeckDetailView(store: store)
            case let .entryList(store):
                EntryListView(store: store)
            case let .reviewSession(store):
                ReviewView(store: store)
                    .navigationBarBackButtonHidden(true)
            case let .settings(store):
                SettingsView(store: store)
            case let .deckStats(store):
                StatsView(store: store)
            }
        }
        .onAppear {
            if store.isSeeding && store.seedingError == nil {
                store.send(.onAppear)
            }
        }
        .fileImporter(
            isPresented: importPickerBinding,
            allowedContentTypes: [.folder],
            allowsMultipleSelection: false,
            onCompletion: handleImportSelection
        )
        .overlay {
            if store.deckList.importDeck.isImporting {
                ZStack {
                    Color.black.opacity(0.08)
                        .ignoresSafeArea()

                    ContentCard {
                        VStack(spacing: AppSpacing.md) {
                            ProgressView()
                            Text("Importing deck…")
                                .font(AppFont.body)
                                .foregroundStyle(AppColor.textSecondary)
                        }
                    }
                    .frame(maxWidth: 240)
                }
            }
        }
        .toast(item: toastDataBinding)
        .modalCard(
            isPresented: milestoneBinding,
            showClose: false
        ) {
            if let milestone = store.showingMilestone {
                MilestoneCelebrationView(streakCount: milestone) {
                    store.send(.milestoneDismissed)
                }
            }
        }
    }

    private var toastDataBinding: Binding<ToastData?> {
        Binding(
            get: {
                guard let message = store.toastMessage else { return nil }
                return ToastData(message: message, style: .error)
            },
            set: { newValue in
                if newValue == nil { store.send(.toastDismissed) }
            }
        )
    }

    private var milestoneBinding: Binding<Bool> {
        Binding(
            get: { store.showingMilestone != nil },
            set: { isPresented in
                if !isPresented { store.send(.milestoneDismissed) }
            }
        )
    }

    private var importPickerBinding: Binding<Bool> {
        Binding(
            get: { store.deckList.importDeck.isPickerPresented },
            set: { isPresented in
                if !isPresented {
                    store.send(.deckList(.importDeck(.pickerDismissed)))
                }
            }
        )
    }

    private func handleImportSelection(_ result: Result<[URL], Error>) {
        switch result {
        case let .success(urls):
            guard let url = urls.first else {
                store.send(.deckList(.importDeck(.pickerDismissed)))
                return
            }
            store.send(.deckList(.importDeck(.bundleSelected(url))))

        case let .failure(error):
            let nsError = error as NSError
            if nsError.code == NSUserCancelledError {
                store.send(.deckList(.importDeck(.pickerDismissed)))
            } else {
                store.send(.deckList(.importDeck(.importFailed(error.localizedDescription))))
            }
        }
    }
}

/// The home screen: daily progress, weekly calendar, streak repair, and deck list.
private struct HomeView: View {
    let store: StoreOf<AppFeature>

    var body: some View {
        ScrollView {
            VStack(spacing: AppSpacing.lg) {
                // Greeting
                Text(greeting)
                    .font(AppFont.title3)
                    .foregroundStyle(AppColor.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, AppSpacing.screenPadding)

                // Daily progress
                DailyProgressView(progress: store.dailyProgress)
                    .padding(.horizontal, AppSpacing.screenPadding)

                // Weekly calendar
                if !store.weekDays.isEmpty {
                    ContentCard {
                        WeeklyCalendarView(days: store.weekDays) { dateString in
                            store.send(.calendarDayTapped(dateString))
                        }
                    }
                    .padding(.horizontal, AppSpacing.screenPadding)
                }

                // Freeze limit message
                if let message = store.freezeLimitMessage {
                    ContentCard {
                        HStack(spacing: AppSpacing.sm) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(AppColor.accent)
                            Text(message)
                                .font(AppFont.body)
                                .foregroundStyle(AppColor.textSecondary)
                            Spacer()
                            Button {
                                store.send(.freezeLimitDismissed)
                            } label: {
                                Image(systemName: "xmark")
                                    .foregroundStyle(AppColor.textTertiary)
                            }
                        }
                    }
                    .padding(.horizontal, AppSpacing.screenPadding)
                }

                // Streak repair offer
                if store.showingRepairOffer, let eligibility = store.repairEligibility {
                    StreakRepairOfferView(
                        eligibility: eligibility,
                        onRepair: { store.send(.repairOfferTapped) },
                        onDismiss: { store.send(.repairOfferDismissed) }
                    )
                    .padding(.horizontal, AppSpacing.screenPadding)
                }

                // Quick start
                if let deck = store.deckList.decks.first(where: { $0.dueCount > 0 }) {
                    RaisedButton("Start Review", icon: "play.fill", variant: .primary, size: .large) {
                        store.send(.deckList(.deckTapped(deck.id)))
                    }
                    .padding(.horizontal, AppSpacing.screenPadding)
                }

                // Deck list
                SectionHeader("Your Decks")

                DeckListView(
                    store: store.scope(state: \.deckList, action: \.deckList)
                )
            }
            .padding(.top, AppSpacing.sm)
        }
    }

    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: .now)
        switch hour {
        case 0..<12: return "Good morning"
        case 12..<17: return "Good afternoon"
        default: return "Good evening"
        }
    }
}

/// Real daily progress card showing XP, streak, and goal progress.
private struct DailyProgressView: View {
    let progress: DailyProgress?

    var body: some View {
        ContentCard {
            if let progress {
                VStack(spacing: AppSpacing.sm) {
                    HStack {
                        StreakBadge(
                            count: progress.streak.currentStreak,
                            isMilestone: StreakMilestones.milestone(for: progress.streak.currentStreak) != nil
                        )
                        Spacer()
                        XPCounter(value: progress.todayXP, style: .compact)
                    }

                    LabeledProgress(
                        title: "Daily Goal",
                        valueText: "\(formatXP(progress.todayXP)) / \(progress.dailyGoal) XP",
                        value: progress.todayXP,
                        total: Double(progress.dailyGoal),
                        style: progress.goalMet ? .primary : .accent
                    )

                    if progress.goalMet {
                        HStack(spacing: AppSpacing.xs) {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(AppColor.primary)
                                .font(.system(size: 14))
                            Text("Goal reached!")
                                .font(AppFont.caption)
                                .foregroundStyle(AppColor.primary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            } else {
                VStack(spacing: AppSpacing.sm) {
                    HStack {
                        StreakBadge(count: 0)
                        Spacer()
                        XPCounter(value: 0, style: .compact)
                    }

                    LabeledProgress(
                        title: "Daily Goal",
                        valueText: "0 / 15 XP",
                        value: 0,
                        total: 15,
                        style: .primary
                    )
                }
            }
        }
    }

    private func formatXP(_ xp: Double) -> String {
        if xp.truncatingRemainder(dividingBy: 1) == 0 {
            return String(format: "%.0f", xp)
        }
        return String(format: "%.1f", xp)
    }
}
