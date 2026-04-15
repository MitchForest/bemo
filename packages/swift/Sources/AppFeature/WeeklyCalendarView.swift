import Core
import SharedUI
import SwiftUI

/// A 7-day calendar strip showing goal/freeze/rest status per day.
struct WeeklyCalendarView: View {
    let days: [DayStatus]
    let onDayTapped: (String) -> Void

    var body: some View {
        HStack(spacing: AppSpacing.sm) {
            ForEach(days) { day in
                dayColumn(day)
            }
        }
    }

    private func dayColumn(_ day: DayStatus) -> some View {
        Button {
            onDayTapped(day.dateString)
        } label: {
            VStack(spacing: AppSpacing.xs) {
                // Day of week label
                Text(dayOfWeekLabel(day.dateString))
                    .font(AppFont.micro)
                    .foregroundStyle(day.isToday ? AppColor.textPrimary : AppColor.textTertiary)

                // Status circle
                Circle()
                    .fill(circleFill(day))
                    .overlay {
                        if shouldShowOutline(day) {
                            Circle().strokeBorder(circleStrokeColor(day), lineWidth: 2)
                        }
                    }
                    .frame(width: 32, height: 32)

                // XP label for past days
                if !day.isFuture && day.xpEarned > 0 {
                    Text(formatXP(day.xpEarned))
                        .font(AppFont.micro)
                        .foregroundStyle(AppColor.textTertiary)
                        .monospacedDigit()
                } else {
                    Text(" ")
                        .font(AppFont.micro)
                }
            }
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity)
    }

    private func circleFill(_ day: DayStatus) -> Color {
        if day.dayType == .freeze {
            return AppColor.accent.opacity(0.8)
        }
        if day.goalMet {
            return AppColor.primary
        }
        if day.isToday && !day.goalMet {
            return .clear
        }
        if day.isFuture {
            return .clear
        }
        // Past day, not met
        if day.dayType == .goal && !day.goalMet && !day.isFuture {
            return AppColor.textTertiary.opacity(0.3)
        }
        return AppColor.textTertiary.opacity(0.2)
    }

    private func shouldShowOutline(_ day: DayStatus) -> Bool {
        (day.isToday && !day.goalMet && day.dayType != .freeze) || day.isFuture
    }

    private func circleStrokeColor(_ day: DayStatus) -> Color {
        if day.isToday {
            return AppColor.primary
        }
        return AppColor.textTertiary.opacity(0.3)
    }

    private func dayOfWeekLabel(_ dateString: String) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        guard let date = formatter.date(from: dateString) else { return "?" }
        let dayFormatter = DateFormatter()
        dayFormatter.dateFormat = "EEE"
        return String(dayFormatter.string(from: date).prefix(1)).uppercased()
    }

    private func formatXP(_ xp: Double) -> String {
        if xp.truncatingRemainder(dividingBy: 1) == 0 {
            return String(format: "%.0f", xp)
        }
        return String(format: "%.1f", xp)
    }
}
