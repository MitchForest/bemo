import SharedUI
import SwiftUI

/// The compose response area shown during review for `.compose` cards.
///
/// Shows an instruction label, a multi-line text field, and a submit button.
/// Mirrors the interaction patterns of `SpeakResponseView` and `HandwriteResponseView`.
struct ComposeResponseView: View {
    let instruction: String
    let compositionText: String
    let isEvaluating: Bool
    let onTextChanged: (String) -> Void
    let onSubmit: () -> Void

    var body: some View {
        VStack(spacing: AppSpacing.md) {
            // Instruction
            Text(instruction)
                .font(AppFont.caption)
                .foregroundStyle(AppColor.textSecondary)
                .multilineTextAlignment(.center)

            // Multi-line text input
            AppTextField(
                "Your Answer",
                text: Binding(
                    get: { compositionText },
                    set: { onTextChanged($0) }
                ),
                placeholder: "Type your answer...",
                icon: "pencil.line",
                axis: .vertical
            )

            // Character count
            Text("\(compositionText.count) characters")
                .font(AppFont.caption2)
                .foregroundStyle(AppColor.textTertiary)
                .frame(maxWidth: .infinity, alignment: .trailing)

            // Submit button
            RaisedButton(
                "Submit",
                icon: "arrow.up.circle.fill",
                size: .large,
                isLoading: isEvaluating
            ) {
                onSubmit()
            }
            .disabled(compositionText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isEvaluating)
        }
        .padding(.horizontal, AppSpacing.screenPadding)
    }
}
