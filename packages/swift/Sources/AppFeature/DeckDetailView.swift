import ComposableArchitecture
import SharedUI
import SwiftUI

struct DeckDetailView: View {
    @Bindable var store: StoreOf<DeckDetailFeature>

    var body: some View {
        Group {
            if store.isLoading {
                ProgressView()
            } else if let loadError = store.loadError {
                ContentCard {
                    VStack(alignment: .leading, spacing: AppSpacing.xs) {
                        Text("Couldn't Load Deck")
                            .font(AppFont.headline)
                            .foregroundStyle(AppColor.textPrimary)
                        Text(loadError)
                            .font(AppFont.body)
                            .foregroundStyle(AppColor.textSecondary)
                    }
                }
                .padding(.horizontal, AppSpacing.screenPadding)
            } else {
                ScrollView {
                    VStack(spacing: AppSpacing.lg) {
                        if !store.description.isEmpty {
                            ContentCard {
                                Text(store.description)
                                    .font(AppFont.body)
                                    .foregroundStyle(AppColor.textSecondary)
                            }
                        }

                        HStack(spacing: AppSpacing.md) {
                            StatCard(
                                icon: "doc.text",
                                label: "Entries",
                                value: "\(store.entryCount)"
                            )
                            StatCard(
                                icon: "rectangle.on.rectangle",
                                label: "Cards",
                                value: "\(store.cardCount)"
                            )
                            StatCard(
                                icon: "clock",
                                label: "Due",
                                value: "\(store.dueCount)"
                            )
                        }

                        RaisedButton("Start Review", icon: "play.fill") {
                            store.send(.startReviewTapped)
                        }
                        .disabled(store.cardCount == 0)

                        HStack(spacing: AppSpacing.md) {
                            GhostButton("Entries", icon: "list.bullet") {
                                store.send(.viewEntriesTapped)
                            }
                            GhostButton("Stats", icon: "chart.bar") {
                                store.send(.viewStatsTapped)
                            }
                        }
                    }
                    .padding(.horizontal, AppSpacing.screenPadding)
                    .padding(.top, AppSpacing.sm)
                }
            }
        }
        .navigationTitle(store.name)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    store.send(.editDeckTapped)
                } label: {
                    Image(systemName: "pencil")
                }
            }
        }
        .sheet(item: $store.scope(state: \.deckEdit, action: \.deckEdit)) { editStore in
            DeckEditView(store: editStore)
        }
        .onAppear {
            store.send(.onAppear)
        }
    }
}
