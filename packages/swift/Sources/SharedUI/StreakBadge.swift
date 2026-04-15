// StreakBadge — Streak display with flame icon and day count.
// Prominent motivational element for the home screen and review completion.

import SwiftUI

// MARK: - Streak Badge

/// Displays the user's current streak with a flame icon and count.
///
/// Features a warm gradient background in the accent color.
/// Scales and bounces for milestone celebrations.
///
/// ```swift
/// StreakBadge(count: 12)
/// StreakBadge(count: 30, isMilestone: true)
/// ```
public struct StreakBadge: View {
    private let count: Int
    private let isMilestone: Bool
    private let size: Size

    public init(count: Int, isMilestone: Bool = false, size: Size = .standard) {
        self.count = count
        self.isMilestone = isMilestone
        self.size = size
    }

    public var body: some View {
        HStack(spacing: size.iconSpacing) {
            Image(systemName: "flame.fill")
                .font(.system(size: size.iconSize, weight: .bold))
                .foregroundStyle(flameGradient)
                .symbolEffect(.bounce, value: isMilestone)

            VStack(alignment: .leading, spacing: 0) {
                Text("\(count)")
                    .font(size.countFont)
                    .foregroundStyle(AppColor.textPrimary)

                if size == .standard {
                    Text(count == 1 ? "day" : "days")
                        .font(AppFont.micro)
                        .foregroundStyle(AppColor.textSecondary)
                }
            }
        }
        .padding(.horizontal, size.horizontalPadding)
        .padding(.vertical, size.verticalPadding)
        .background(AppColor.accentTint, in: Capsule())
        .overlay {
            Capsule().strokeBorder(AppColor.accent.opacity(0.3), lineWidth: 1)
        }
    }

    private var flameGradient: some ShapeStyle {
        LinearGradient(
            colors: [Color(hex: 0xFF6B35), Color(hex: 0xFFB020)],
            startPoint: .bottom,
            endPoint: .top
        )
    }
}

// MARK: - Size

extension StreakBadge {
    /// Size presets for the streak badge.
    public enum Size: Sendable {
        /// Compact for toolbars and inline display.
        case compact
        /// Standard size for cards and home screen.
        case standard

        var iconSize: CGFloat {
            switch self {
            case .compact: 14
            case .standard: 22
            }
        }

        var countFont: Font {
            switch self {
            case .compact: AppFont.headline
            case .standard: AppFont.title2
            }
        }

        var iconSpacing: CGFloat {
            switch self {
            case .compact: 4
            case .standard: 6
            }
        }

        var horizontalPadding: CGFloat {
            switch self {
            case .compact: 10
            case .standard: 14
            }
        }

        var verticalPadding: CGFloat {
            switch self {
            case .compact: 6
            case .standard: 10
            }
        }
    }
}

// MARK: - Previews

#Preview("Streak Badges") {
    VStack(spacing: 20) {
        StreakBadge(count: 1, size: .compact)
        StreakBadge(count: 7)
        StreakBadge(count: 30, isMilestone: true)
        StreakBadge(count: 100, isMilestone: true)
        StreakBadge(count: 365, isMilestone: true)
    }
    .padding(20)
    .background(AppColor.background)
}
