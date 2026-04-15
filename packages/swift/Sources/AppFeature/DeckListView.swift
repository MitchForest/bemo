import ComposableArchitecture
import Persistence
import SharedUI
import SwiftUI

private struct ImportFeedbackBanner {
    let title: String
    let message: String
    let icon: String
    let color: Color
}

struct DeckListView: View {
    @Bindable var store: StoreOf<DeckListFeature>

    var body: some View {
        VStack(spacing: AppSpacing.md) {
            if let feedback = importFeedback {
                ContentCard {
                    HStack(alignment: .top, spacing: AppSpacing.sm) {
                        Image(systemName: feedback.icon)
                            .foregroundStyle(feedback.color)
                            .font(.system(size: 16, weight: .semibold))

                        VStack(alignment: .leading, spacing: AppSpacing.xs) {
                            Text(feedback.title)
                                .font(AppFont.bodyBold)
                                .foregroundStyle(AppColor.textPrimary)
                            Text(feedback.message)
                                .font(AppFont.body)
                                .foregroundStyle(AppColor.textSecondary)
                        }

                        Spacer(minLength: 0)

                        Button {
                            store.send(.importDeck(.feedbackDismissed))
                        } label: {
                            Image(systemName: "xmark")
                                .foregroundStyle(AppColor.textTertiary)
                        }
                    }
                }
            }
            Group {
                if store.isLoading {
                    ProgressView()
                } else if let loadError = store.loadError {
                    ContentCard {
                        VStack(alignment: .leading, spacing: AppSpacing.xs) {
                            Text("Couldn't Load Decks")
                                .font(AppFont.headline)
                                .foregroundStyle(AppColor.textPrimary)
                            Text(loadError)
                                .font(AppFont.body)
                                .foregroundStyle(AppColor.textSecondary)
                        }
                    }
                } else if store.decks.isEmpty {
                    EmptyState(
                        icon: "rectangle.stack",
                        title: "No Decks Yet",
                        subtitle: "Create a deck or import one to get started."
                    )
                } else {
                    VStack(spacing: AppSpacing.md) {
                        ForEach(store.decks) { deck in
                            Button {
                                store.send(.deckTapped(deck.id))
                            } label: {
                                DeckCardView(deck: deck)
                            }
                            .pressEffect()
                        }
                    }
                }
            }
        }
        .padding(.horizontal, AppSpacing.screenPadding)
        .sheet(item: $store.scope(state: \.deckEdit, action: \.deckEdit)) { editStore in
            DeckEditView(store: editStore)
        }
    }

    private var importFeedback: ImportFeedbackBanner? {
        if let name = store.importDeck.importedDeckName {
            return ImportFeedbackBanner(
                title: "Import Complete",
                message: "\"\(name)\" is ready to review.",
                icon: "checkmark.circle.fill",
                color: AppColor.primary
            )
        }

        if let message = store.importDeck.importError {
            return ImportFeedbackBanner(
                title: "Import Failed",
                message: message,
                icon: "exclamationmark.circle.fill",
                color: AppColor.destructive
            )
        }

        return nil
    }
}

private struct DeckCardView: View {
    let deck: DeckSummary

    var body: some View {
        ContentCard {
            VStack(alignment: .leading, spacing: AppSpacing.sm) {
                Text(deck.name)
                    .font(AppFont.title2)
                    .foregroundStyle(AppColor.textPrimary)
                    .frame(maxWidth: .infinity, alignment: .leading)

                if !deck.description.isEmpty {
                    Text(deck.description)
                        .font(AppFont.body)
                        .foregroundStyle(AppColor.textSecondary)
                        .lineLimit(2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                HStack(spacing: AppSpacing.lg) {
                    InlineStat(icon: "doc.text", value: "\(deck.entryCount)")
                    InlineStat(icon: "rectangle.on.rectangle", value: "\(deck.cardCount)")
                    InlineStat(icon: "clock", value: "\(deck.dueCount)")
                }
            }
        }
    }
}
