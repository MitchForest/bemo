import SharedUI
import SwiftUI

/// The type response area shown during review for `.type` cards (cued recall).
///
/// Shows a single-line text field, an optional first-letter hint, and a submit button.
/// Reuses the compose text state/actions from `ReviewFeature`.
struct TypeResponseView: View {
    let hint: String?
    let text: String
    let isEvaluating: Bool
    let onTextChanged: (String) -> Void
    let onSubmit: () -> Void

    var body: some View {
        VStack(spacing: AppSpacing.md) {
            // First-letter hint for cued recall
            if let hint {
                Text(hint)
                    .font(.system(.title2, design: .monospaced))
                    .foregroundStyle(AppColor.textSecondary)
                    .tracking(2)
            }

            // Single-line text input
            AppTextField(
                "Your Answer",
                text: Binding(
                    get: { text },
                    set: { onTextChanged($0) }
                ),
                placeholder: "Type your answer...",
                icon: "character.cursor.ibeam"
            )

            // Submit button
            RaisedButton(
                "Submit",
                icon: "arrow.up.circle.fill",
                size: .large,
                isLoading: isEvaluating
            ) {
                onSubmit()
            }
            .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isEvaluating)
        }
        .padding(.horizontal, AppSpacing.screenPadding)
    }
}
