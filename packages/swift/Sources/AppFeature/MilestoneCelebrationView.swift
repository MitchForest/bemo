import SharedUI
import SwiftUI

/// Content for the streak milestone celebration modal.
struct MilestoneCelebrationView: View {
    let streakCount: Int
    let onDismiss: () -> Void

    var body: some View {
        VStack(spacing: AppSpacing.xl) {
            StreakBadge(count: streakCount, isMilestone: true)

            Text(title)
                .font(AppFont.title)
                .foregroundStyle(AppColor.textPrimary)
                .multilineTextAlignment(.center)

            Text(message)
                .font(AppFont.body)
                .foregroundStyle(AppColor.textSecondary)
                .multilineTextAlignment(.center)

            RaisedButton(buttonText, variant: .accent) {
                onDismiss()
            }
        }
    }

    private var title: String {
        switch streakCount {
        case 7: return "One Week Strong!"
        case 30: return "A Full Month!"
        case 100: return "Triple Digits!"
        case 365: return "A Full Year!"
        default: return "\(streakCount) Day Streak!"
        }
    }

    private var message: String {
        switch streakCount {
        case 7: return "You're building a habit. Keep showing up!"
        case 30: return "Your consistency is paying off. A full month of learning."
        case 100: return "You're in rare company. 100 days of dedicated practice."
        case 365: return "Incredible dedication. A full year of daily learning!"
        default: return "Keep up the great work!"
        }
    }

    private var buttonText: String {
        switch streakCount {
        case 365: return "Amazing!"
        default: return "Keep Going"
        }
    }
}
