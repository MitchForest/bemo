import SharedUI
import SwiftUI

/// Two-button response for Recall mode: "Got it" / "Missed".
/// Shows the expected answer prominently (the user is self-grading).
struct RecallResponseView: View {
    let expectedAnswer: String
    let onRecall: (Bool) -> Void

    var body: some View {
        VStack(spacing: AppSpacing.lg) {
            // Reveal the answer
            ContentCard {
                VStack(spacing: AppSpacing.sm) {
                    Text("Answer")
                        .font(AppFont.caption)
                        .foregroundStyle(AppColor.textTertiary)
                    Text(expectedAnswer)
                        .font(AppFont.title)
                        .foregroundStyle(AppColor.textPrimary)
                        .multilineTextAlignment(.center)
                }
                .padding(AppSpacing.md)
                .frame(maxWidth: .infinity)
            }

            // Self-grading buttons
            HStack(spacing: AppSpacing.md) {
                GhostButton("Missed", icon: "xmark", variant: .destructive, size: .large) {
                    onRecall(false)
                }

                RaisedButton("Got it", icon: "checkmark", variant: .primary, size: .large) {
                    onRecall(true)
                }
            }
        }
        .padding(.horizontal, AppSpacing.screenPadding)
    }
}
