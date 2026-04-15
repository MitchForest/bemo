import Core
import SharedUI
import SwiftUI

/// Card shown on the home screen when the user can repair a broken streak.
struct StreakRepairOfferView: View {
    let eligibility: RepairEligibility
    let onRepair: () -> Void
    let onDismiss: () -> Void

    private var eligibleMessage: String {
        """
        Complete a catch-up session to repair it. You need \(Int(eligibility.requiredXP)) XP \
        (2\u{00D7} your daily goal).
        """
    }

    private var ineligibleMessage: String {
        "You've already repaired a streak this month (\(eligibility.repairsUsedLast30Days) used in the last 30 days)."
    }

    var body: some View {
        ContentCard {
            VStack(spacing: AppSpacing.md) {
                HStack(spacing: AppSpacing.sm) {
                    Image(systemName: "flame.fill")
                        .foregroundStyle(AppColor.gradeIncorrect)
                    Text("Your streak broke!")
                        .font(AppFont.headline)
                        .foregroundStyle(AppColor.textPrimary)
                    Spacer()
                }

                if eligibility.isEligible {
                    Text(eligibleMessage)
                        .font(AppFont.body)
                        .foregroundStyle(AppColor.textSecondary)

                    HStack(spacing: AppSpacing.md) {
                        GhostButton("Not Now", variant: .secondary) {
                            onDismiss()
                        }

                        RaisedButton("Repair Streak", variant: .accent) {
                            onRepair()
                        }
                    }
                } else {
                    Text(ineligibleMessage)
                        .font(AppFont.body)
                        .foregroundStyle(AppColor.textSecondary)

                    GhostButton("Dismiss", variant: .secondary) {
                        onDismiss()
                    }
                }
            }
        }
    }
}
