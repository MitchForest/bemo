import ComposableArchitecture
import Core
import SharedUI
import SwiftUI

struct EntryAddView: View {
    @Bindable var store: StoreOf<EntryAddFeature>

    init(store: StoreOf<EntryAddFeature>) {
        self.store = store
    }

    public var body: some View {
        NavigationStack {
            Group {
                if store.isLoading {
                    ProgressView()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ScrollView {
                        VStack(spacing: AppSpacing.lg) {
                            fieldInputs
                            templatePreview
                            saveButton

                            if let error = store.saveError {
                                Text(error)
                                    .font(AppFont.caption)
                                    .foregroundStyle(AppColor.destructive)
                            }
                        }
                        .padding(AppSpacing.screenPadding)
                    }
                }
            }
            .background(AppColor.background)
            .navigationTitle("Add Entry")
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
            .onAppear {
                store.send(.onAppear)
            }
        }
    }

    @ViewBuilder
    private var fieldInputs: some View {
        VStack(spacing: AppSpacing.md) {
            ForEach(store.entryTypeFields, id: \.id) { field in
                if isEditableField(field) {
                    AppTextField(
                        field.name,
                        text: Binding(
                            get: { store.fieldInputs[field.name] ?? "" },
                            set: { store.send(.fieldChanged(name: field.name, value: $0)) }
                        ),
                        placeholder: placeholderFor(field),
                        axis: field.type == .passage || field.type == .richText ? .vertical : .horizontal
                    )
                } else {
                    HStack {
                        Text(field.name)
                            .font(AppFont.caption)
                            .foregroundStyle(AppColor.textSecondary)
                        Spacer()
                        Text("Imported only")
                            .font(AppFont.caption)
                            .foregroundStyle(AppColor.textTertiary)
                    }
                    .padding(.vertical, AppSpacing.sm)
                }
            }
        }
    }

    @ViewBuilder
    private var templatePreview: some View {
        if !store.templatePreviews.isEmpty {
            VStack(alignment: .leading, spacing: AppSpacing.sm) {
                SectionHeader("Cards generated")
                ForEach(store.templatePreviews, id: \.self) { name in
                    HStack(spacing: AppSpacing.sm) {
                        Image(systemName: "rectangle.on.rectangle")
                            .font(.system(size: 14))
                            .foregroundStyle(AppColor.textTertiary)
                        Text(name)
                            .font(AppFont.body)
                            .foregroundStyle(AppColor.textPrimary)
                    }
                }
            }
        }
    }

    private var saveButton: some View {
        RaisedButton(
            "Add Entry",
            icon: "plus",
            isLoading: store.isSaving
        ) {
            store.send(.saveTapped)
        }
    }

    private func placeholderFor(_ field: FieldDefinition) -> String {
        if field.type == .number { return "Enter a number" }
        if field.type == .enum { return "Enter a value" }
        return "Enter \(field.name)"
    }
}
