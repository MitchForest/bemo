// StatCard — Compact metric display card for stats like XP, streaks, and retention.
// Designed for dashboard rows and summary panels.

import SwiftUI

// MARK: - Stat Card

/// A compact card displaying a labeled metric with an icon.
///
/// Used for XP totals, streak counts, retention percentages,
/// and other at-a-glance statistics.
///
/// ```swift
/// StatCard(
///     icon: "flame.fill",
///     iconColor: AppColor.accent,
///     label: "Current Streak",
///     value: "12 days"
/// )
/// ```
public struct StatCard: View {
    private let icon: String
    private let iconColor: Color
    private let label: String
    private let value: String
    private let trend: Trend?

    public init(
        icon: String,
        iconColor: Color = AppColor.primary,
        label: String,
        value: String,
        trend: Trend? = nil
    ) {
        self.icon = icon
        self.iconColor = iconColor
        self.label = label
        self.value = value
        self.trend = trend
    }

    public var body: some View {
        HStack(spacing: AppSpacing.md) {
            IconBadge(icon, color: iconColor, size: 44)

            VStack(alignment: .leading, spacing: AppSpacing.xxxs) {
                Text(label)
                    .font(AppFont.caption)
                    .foregroundStyle(AppColor.textSecondary)

                HStack(spacing: AppSpacing.xs) {
                    Text(value)
                        .font(AppFont.title3)
                        .foregroundStyle(AppColor.textPrimary)

                    if let trend {
                        trend.badge
                    }
                }
            }

            Spacer(minLength: 0)
        }
        .cardStyle()
    }
}

// MARK: - Trend

/// Directional trend indicator for stat cards.
public enum Trend: Sendable {
    case up(String)
    case down(String)
    case neutral(String)

    @ViewBuilder var badge: some View {
        switch self {
        case .up(let text):
            trendPill(text: text, icon: "arrow.up", color: AppColor.primary)
        case .down(let text):
            trendPill(text: text, icon: "arrow.down", color: AppColor.destructive)
        case .neutral(let text):
            trendPill(text: text, icon: "minus", color: AppColor.textTertiary)
        }
    }

    private func trendPill(text: String, icon: String, color: Color) -> some View {
        HStack(spacing: 2) {
            Image(systemName: icon)
                .font(.system(size: 8, weight: .black))
            Text(text)
                .font(AppFont.micro)
        }
        .foregroundStyle(color)
        .padding(.horizontal, 6)
        .padding(.vertical, 2)
        .background(color.opacity(0.10), in: Capsule())
    }
}

// MARK: - Inline Stat (smaller variant for rows)

/// A minimal stat display for use inside other components.
///
/// Shows icon + value in a compact horizontal layout.
/// Use in list rows, card footers, or inline with other text.
///
/// ```swift
/// InlineStat(icon: "star.fill", value: "24 XP", color: AppColor.accent)
/// ```
public struct InlineStat: View {
    private let icon: String
    private let value: String
    private let color: Color

    public init(icon: String, value: String, color: Color = AppColor.textSecondary) {
        self.icon = icon
        self.value = value
        self.color = color
    }

    public var body: some View {
        HStack(spacing: AppSpacing.xxs) {
            Image(systemName: icon)
                .font(.system(size: 11, weight: .semibold))
            Text(value)
                .font(AppFont.caption)
        }
        .foregroundStyle(color)
    }
}

// MARK: - Previews

#Preview("Stat Cards") {
    VStack(spacing: 12) {
        StatCard(
            icon: "flame.fill",
            iconColor: AppColor.accent,
            label: "Current Streak",
            value: "12 days",
            trend: .up("+3")
        )

        StatCard(
            icon: "star.fill",
            iconColor: AppColor.primary,
            label: "Total XP",
            value: "1,248"
        )

        StatCard(
            icon: "chart.line.uptrend.xyaxis",
            iconColor: AppColor.secondary,
            label: "Retention",
            value: "87%",
            trend: .down("-2%")
        )
    }
    .padding(AppSpacing.screenPadding)
    .background(AppColor.background)
}

#Preview("Inline Stats") {
    HStack(spacing: 16) {
        InlineStat(icon: "star.fill", value: "24 XP", color: AppColor.accent)
        InlineStat(icon: "clock", value: "5 min", color: AppColor.textSecondary)
        InlineStat(icon: "checkmark.circle", value: "87%", color: AppColor.primary)
    }
    .padding(20)
    .background(AppColor.background)
}
