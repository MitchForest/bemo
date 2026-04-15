// Pill — Capsule-shaped badge for status, tags, and counts.
// Small, colorful indicators used throughout the app.

import SwiftUI

// MARK: - Pill Style

/// Visual style for pills.
public enum PillStyle: Sendable {
    /// Solid fill with white text.
    case filled(ButtonVariant)
    /// Subtle tinted background with colored text.
    case tinted(ButtonVariant)
    /// Neutral muted appearance.
    case muted

    var backgroundColor: Color {
        switch self {
        case .filled(let variant): variant.faceColor
        case .tinted(let variant): variant.faceColor.opacity(0.12)
        case .muted: AppColor.surfaceRecessed
        }
    }

    var foregroundColor: Color {
        switch self {
        case .filled(let variant): variant.labelColor
        case .tinted(let variant): variant.faceColor
        case .muted: AppColor.textSecondary
        }
    }
}

/// Size presets for pills.
public enum PillSize: Sendable {
    /// Compact pill for inline use.
    case small
    /// Standard pill.
    case medium

    var verticalPadding: CGFloat {
        switch self {
        case .small: 3
        case .medium: 6
        }
    }

    var horizontalPadding: CGFloat {
        switch self {
        case .small: 8
        case .medium: 12
        }
    }

    var font: Font {
        switch self {
        case .small: AppFont.micro
        case .medium: AppFont.caption
        }
    }

    var iconSize: CGFloat {
        switch self {
        case .small: 9
        case .medium: 11
        }
    }
}

// MARK: - Pill

/// A capsule-shaped badge for labels, counts, and status indicators.
///
/// ```swift
/// Pill("NEW", style: .filled(.primary))
/// Pill("12 XP", icon: "star.fill", style: .tinted(.accent))
/// Pill("3 Left", style: .muted, size: .small)
/// ```
public struct Pill: View {
    private let title: String
    private let icon: String?
    private let style: PillStyle
    private let size: PillSize

    public init(
        _ title: String,
        icon: String? = nil,
        style: PillStyle = .tinted(.primary),
        size: PillSize = .medium
    ) {
        self.title = title
        self.icon = icon
        self.style = style
        self.size = size
    }

    public var body: some View {
        HStack(spacing: AppSpacing.xxs) {
            if let icon {
                Image(systemName: icon)
                    .font(.system(size: size.iconSize, weight: .bold))
            }
            Text(title)
                .font(size.font)
        }
        .foregroundStyle(style.foregroundColor)
        .padding(.horizontal, size.horizontalPadding)
        .padding(.vertical, size.verticalPadding)
        .background(style.backgroundColor, in: Capsule())
    }
}

// MARK: - Previews

#Preview("Pills") {
    VStack(spacing: 16) {
        HStack(spacing: 8) {
            Pill("NEW", style: .filled(.primary))
            Pill("PRO", style: .filled(.purple))
            Pill("DUE", style: .filled(.destructive))
        }

        HStack(spacing: 8) {
            Pill("12 XP", icon: "star.fill", style: .tinted(.accent))
            Pill("6-day streak", icon: "flame.fill", style: .tinted(.primary))
            Pill("Review", icon: "clock", style: .tinted(.secondary))
        }

        HStack(spacing: 8) {
            Pill("3 Left", style: .muted)
            Pill("Easy", style: .muted, size: .small)
            Pill("Hard", style: .muted, size: .small)
        }
    }
    .padding(20)
    .background(AppColor.background)
}
