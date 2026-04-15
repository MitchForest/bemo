// ProgressBar — Animated progress bar for XP, session progress, and goals.
// Rounded capsule shape with smooth fill animation.

import SwiftUI

// MARK: - Progress Bar Style

/// Visual style for progress bars.
public enum ProgressBarStyle: Sendable {
    /// Green for XP and general progress.
    case primary
    /// Amber for streaks and achievements.
    case accent
    /// Blue for session/time progress.
    case secondary
    /// Custom color pair.
    case custom(fill: Color, track: Color)

    var fillColor: Color {
        switch self {
        case .primary: AppColor.primary
        case .accent: AppColor.accent
        case .secondary: AppColor.secondary
        case .custom(let fill, _): fill
        }
    }

    var trackColor: Color {
        switch self {
        case .custom(_, let track): track
        default: AppColor.surfaceRecessed
        }
    }
}

// MARK: - Progress Bar

/// An animated horizontal progress bar with rounded capsule shape.
///
/// The fill animates smoothly when the value changes. Supports
/// an optional label overlay showing current/total or percentage.
///
/// ```swift
/// ProgressBar(value: 12.5, total: 15.0, style: .accent)
///
/// ProgressBar(value: 0.87, label: "87%")
/// ```
public struct ProgressBar: View {
    private let value: Double
    private let total: Double
    private let style: ProgressBarStyle
    private let height: CGFloat
    private let label: String?
    private let showLabel: Bool

    public init(
        value: Double,
        total: Double = 1.0,
        style: ProgressBarStyle = .primary,
        height: CGFloat = 12,
        label: String? = nil,
        showLabel: Bool = false
    ) {
        self.value = value
        self.total = total
        self.style = style
        self.height = height
        self.label = label
        self.showLabel = showLabel || label != nil
    }

    private var progress: Double {
        guard total > 0 else { return 0 }
        return min(max(value / total, 0), 1)
    }

    public var body: some View {
        VStack(spacing: AppSpacing.xs) {
            if showLabel {
                HStack {
                    if let label {
                        Text(label)
                    } else {
                        Text("\(Int(value))/\(Int(total))")
                    }
                    Spacer()
                    Text("\(Int(progress * 100))%")
                }
                .font(AppFont.caption)
                .foregroundStyle(AppColor.textSecondary)
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    // Track
                    Capsule()
                        .fill(style.trackColor)

                    // Fill
                    Capsule()
                        .fill(style.fillColor)
                        .frame(width: max(geo.size.width * progress, height))
                }
            }
            .frame(height: height)
            .animation(.spring(duration: 0.4, bounce: 0.15), value: progress)
        }
    }
}

// MARK: - Labeled Progress (stacked variant)

/// A progress bar with a title, value text, and progress indicator.
///
/// Used for goal tracking, daily XP progress, and session status.
///
/// ```swift
/// LabeledProgress(
///     title: "Daily Goal",
///     valueText: "12.5 / 15 XP",
///     value: 12.5,
///     total: 15,
///     style: .accent
/// )
/// ```
public struct LabeledProgress: View {
    private let title: String
    private let valueText: String
    private let value: Double
    private let total: Double
    private let style: ProgressBarStyle

    public init(
        title: String,
        valueText: String,
        value: Double,
        total: Double,
        style: ProgressBarStyle = .primary
    ) {
        self.title = title
        self.valueText = valueText
        self.value = value
        self.total = total
        self.style = style
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            HStack {
                Text(title)
                    .font(AppFont.headline)
                    .foregroundStyle(AppColor.textPrimary)
                Spacer()
                Text(valueText)
                    .font(AppFont.caption)
                    .foregroundStyle(style.fillColor)
            }

            ProgressBar(value: value, total: total, style: style, height: 10)
        }
    }
}

// MARK: - Previews

#Preview("Progress Bars") {
    VStack(spacing: 24) {
        ProgressBar(value: 0.7, style: .primary, height: 12)
        ProgressBar(value: 0.45, style: .accent, height: 12)
        ProgressBar(value: 0.9, style: .secondary, height: 8)
        ProgressBar(value: 12.5, total: 15, style: .accent, height: 14, showLabel: true)
        ProgressBar(value: 0.33, style: .primary, height: 6)

        LabeledProgress(
            title: "Daily Goal",
            valueText: "12.5 / 15 XP",
            value: 12.5,
            total: 15,
            style: .accent
        )
    }
    .padding(AppSpacing.screenPadding)
    .background(AppColor.background)
}
