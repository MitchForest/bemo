import SharedUI
import SwiftUI

/// Session summary shown when all cards have been reviewed.
struct ReviewCompleteView: View {
    let summary: ReviewSessionSummary
    let onDismiss: () -> Void

    @State private var showSeal = false
    @State private var showTitle = false
    @State private var showStats = false
    @State private var showButton = false

    var body: some View {
        VStack(spacing: AppSpacing.xxl) {
            Spacer()

            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 64))
                .foregroundStyle(AppColor.primary)
                .scaleEffect(showSeal ? 1 : 0)
                .opacity(showSeal ? 1 : 0)

            Text("Session Complete")
                .font(AppFont.largeTitle)
                .foregroundStyle(AppColor.textPrimary)
                .opacity(showTitle ? 1 : 0)

            VStack(spacing: AppSpacing.lg) {
                statRow(icon: "square.stack", label: "Cards Reviewed", value: "\(summary.cardsReviewed)")
                statRow(icon: "target", label: "Accuracy", value: "\(Int(summary.accuracy * 100))%")
                statRow(icon: "star.fill", label: "XP Earned", value: String(format: "%.1f", summary.totalXP))
            }
            .padding(AppSpacing.xl)
            .background(AppColor.surface)
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .padding(.horizontal, AppSpacing.screenPadding)
            .offset(y: showStats ? 0 : 20)
            .opacity(showStats ? 1 : 0)

            Spacer()

            RaisedButton("Done", variant: .primary, size: .large) {
                onDismiss()
            }
            .padding(.horizontal, AppSpacing.screenPadding)
            .padding(.bottom, AppSpacing.xl)
            .opacity(showButton ? 1 : 0)
        }
        .background(AppColor.background)
        .onAppear {
            withAnimation(.spring(response: 0.5, dampingFraction: 0.7).delay(0.1)) {
                showSeal = true
            }
            withAnimation(.easeOut(duration: 0.3).delay(0.25)) {
                showTitle = true
            }
            withAnimation(.easeOut(duration: 0.35).delay(0.4)) {
                showStats = true
            }
            withAnimation(.easeOut(duration: 0.3).delay(0.6)) {
                showButton = true
            }
        }
    }

    private func statRow(icon: String, label: String, value: String) -> some View {
        HStack {
            Image(systemName: icon)
                .font(.system(size: AppSpacing.iconSmall))
                .foregroundStyle(AppColor.textTertiary)
                .frame(width: AppSpacing.iconLarge)
            Text(label)
                .font(AppFont.body)
                .foregroundStyle(AppColor.textSecondary)
            Spacer()
            Text(value)
                .font(AppFont.bodyBold)
                .foregroundStyle(AppColor.textPrimary)
        }
    }
}
