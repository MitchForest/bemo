import ComposableArchitecture
import Persistence
import SharedUI
import SwiftUI

struct EntryListView: View {
    @Bindable var store: StoreOf<EntryListFeature>

    var body: some View {
        Group {
            if store.isLoading {
                ProgressView()
            } else if let loadError = store.loadError {
                ContentCard {
                    VStack(alignment: .leading, spacing: AppSpacing.xs) {
                        Text("Couldn't Load Entries")
                            .font(AppFont.headline)
                            .foregroundStyle(AppColor.textPrimary)
                        Text(loadError)
                            .font(AppFont.body)
                            .foregroundStyle(AppColor.textSecondary)
                    }
                }
                .padding(.horizontal, AppSpacing.screenPadding)
            } else if store.entries.isEmpty {
                EmptyState(
                    icon: "doc.text",
                    title: "No Entries Yet",
                    subtitle: "Tap + to add an entry."
                )
            } else {
                ScrollView {
                    VStack(spacing: AppSpacing.md) {
                        ContentCard(padding: 0) {
                            VStack(spacing: 0) {
                                ForEach(Array(store.entries.enumerated()), id: \.element.id) { index, entry in
                                    EntryRow(entry: entry) {
                                        store.send(.deleteEntryTapped(entry.id))
                                    }

                                    if index < store.entries.count - 1 {
                                        AppDivider(indented: true)
                                            .padding(.horizontal, AppSpacing.cardPadding)
                                    }
                                }
                            }
                            .padding(.vertical, AppSpacing.sm)
                        }
                    }
                    .padding(.horizontal, AppSpacing.screenPadding)
                    .padding(.top, AppSpacing.sm)
                }
            }
        }
        .navigationTitle("Entries")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    store.send(.addEntryTapped)
                } label: {
                    Image(systemName: "plus")
                }
            }
        }
        .sheet(item: $store.scope(state: \.addEntry, action: \.addEntry)) { addStore in
            EntryAddView(store: addStore)
        }
        .onAppear {
            store.send(.onAppear)
        }
    }
}

private struct EntryRow: View {
    let entry: EntrySummary
    let onDelete: () -> Void

    var body: some View {
        ListRow(
            icon: "doc.text",
            iconColor: AppColor.secondary,
            title: entry.title,
            subtitle: entry.subtitle.isEmpty ? nil : entry.subtitle
        ) {
            Pill("\(entry.cardCount)", style: .muted, size: .small)
        }
        .padding(.horizontal, AppSpacing.cardPadding)
        .contextMenu {
            Button(role: .destructive) {
                onDelete()
            } label: {
                Label("Delete", systemImage: "trash")
            }
        }
    }
}
