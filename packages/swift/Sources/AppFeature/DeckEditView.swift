import ComposableArchitecture
import SharedUI
import SwiftUI

struct DeckEditView: View {
    @Bindable var store: StoreOf<DeckEditFeature>

    init(store: StoreOf<DeckEditFeature>) {
        self.store = store
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: AppSpacing.lg) {
                    AppTextField(
                        "Name",
                        text: $store.name.sending(\.nameChanged),
                        placeholder: "Deck name",
                        icon: "rectangle.stack",
                        error: store.saveError
                    )

                    AppTextField(
                        "Description",
                        text: $store.description.sending(\.descriptionChanged),
                        placeholder: "What is this deck about?",
                        icon: "text.alignleft",
                        axis: .vertical
                    )

                    RaisedButton(
                        store.isNew ? "Create Deck" : "Save Changes",
                        icon: store.isNew ? "plus" : "checkmark",
                        isLoading: store.isSaving
                    ) {
                        store.send(.saveTapped)
                    }
                    .disabled(store.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                .padding(AppSpacing.screenPadding)
            }
            .background(AppColor.background)
            .navigationTitle(store.isNew ? "New Deck" : "Edit Deck")
            #if !os(macOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        store.send(.dismissTapped)
                    }
                }
            }
        }
    }
}
