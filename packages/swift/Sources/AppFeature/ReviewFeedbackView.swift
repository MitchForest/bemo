import Core
import SharedUI
import SwiftUI

/// Brief feedback overlay shown after answering a card.
/// Green check + XP on correct, coral X + feedback on incorrect.
struct ReviewFeedbackView: View {
    let grade: Grade
    let xpEarned: Double
    let onTap: () -> Void

    var body: some View {
        VStack(spacing: AppSpacing.md) {
            Image(systemName: grade.correct ? "checkmark.circle.fill" : "xmark.circle.fill")
                .font(.system(size: 48))
                .foregroundStyle(grade.correct ? AppColor.gradeCorrect : AppColor.gradeIncorrect)

            if grade.correct && xpEarned > 0 {
                Text("+\(String(format: "%.1f", xpEarned)) XP")
                    .font(AppFont.headline)
                    .foregroundStyle(AppColor.accent)
            }

            if !grade.correct && !grade.feedback.isEmpty {
                Text(grade.feedback)
                    .font(AppFont.body)
                    .foregroundStyle(AppColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, AppSpacing.xl)
            }
        }
        .padding(AppSpacing.xxl)
        .frame(maxWidth: .infinity)
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .padding(.horizontal, AppSpacing.xxl)
        .onTapGesture { onTap() }
        .transition(.scale.combined(with: .opacity))
    }
}

/// Prompt shown when automatic grading falls back to self-assessment.
struct SelfGradePromptView: View {
    let feedback: String
    let expectedAnswer: String
    let onCorrect: () -> Void
    let onIncorrect: () -> Void

    var body: some View {
        VStack(spacing: AppSpacing.lg) {
            Image(systemName: "questionmark.circle.fill")
                .font(.system(size: 48))
                .foregroundStyle(AppColor.accent)

            Text("Check Your Answer")
                .font(AppFont.title3)
                .foregroundStyle(AppColor.textPrimary)

            Text(feedback)
                .font(AppFont.body)
                .foregroundStyle(AppColor.textSecondary)
                .multilineTextAlignment(.center)

            Text("Expected answer: \(expectedAnswer)")
                .font(AppFont.caption)
                .foregroundStyle(AppColor.textTertiary)
                .multilineTextAlignment(.center)

            VStack(spacing: AppSpacing.md) {
                RaisedButton(
                    "I Got It",
                    icon: "checkmark.circle.fill",
                    variant: .primary
                ) {
                    onCorrect()
                }

                GhostButton(
                    "I Missed It",
                    icon: "xmark.circle",
                    variant: .destructive
                ) {
                    onIncorrect()
                }
            }
        }
        .padding(AppSpacing.xxl)
        .frame(maxWidth: .infinity)
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .padding(.horizontal, AppSpacing.xxl)
        .transition(.scale.combined(with: .opacity))
    }
}
