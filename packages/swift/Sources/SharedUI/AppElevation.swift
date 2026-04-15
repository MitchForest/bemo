// AppElevation — Corner radii, shadows, and border styles.
// Consistent depth and shape language across all components.

import SwiftUI

// MARK: - Corner Radii

/// Standard corner radius values.
///
/// Every rounded shape in the app uses one of these values
/// for visual consistency.
public enum AppRadius {

    /// 6pt — small elements: pills, inline badges.
    public static let xs: CGFloat = 6

    /// 8pt — compact components: small buttons, tags.
    public static let sm: CGFloat = 8

    /// 12pt — medium components: text fields, cards.
    public static let md: CGFloat = 12

    /// 16pt — standard cards and containers.
    public static let lg: CGFloat = 16

    /// 20pt — prominent cards and modals.
    public static let xl: CGFloat = 20

    /// 24pt — large modals and sheets.
    public static let xxl: CGFloat = 24

}

// MARK: - Shadow Levels

/// Shadow intensity levels for depth hierarchy.
public enum AppShadow: Sendable {
    case none
    case subtle
    case low
    case medium
    case high

    public var color: Color {
        switch self {
        case .none: .clear
        case .subtle: .black.opacity(0.04)
        case .low: .black.opacity(0.06)
        case .medium: .black.opacity(0.10)
        case .high: .black.opacity(0.15)
        }
    }

    public var radius: CGFloat {
        switch self {
        case .none: 0
        case .subtle: 2
        case .low: 4
        case .medium: 8
        case .high: 16
        }
    }

    public var y: CGFloat {
        switch self {
        case .none: 0
        case .subtle: 1
        case .low: 2
        case .medium: 4
        case .high: 8
        }
    }
}

// MARK: - View Modifiers

extension View {
    /// Applies a standardized shadow from the elevation system.
    public func appShadow(_ level: AppShadow) -> some View {
        shadow(color: level.color, radius: level.radius, x: 0, y: level.y)
    }

    /// Applies a rounded border using design system colors.
    public func appBorder(
        color: Color = AppColor.border,
        width: CGFloat = 1,
        radius: CGFloat = AppRadius.lg
    ) -> some View {
        overlay {
            RoundedRectangle(cornerRadius: radius)
                .strokeBorder(color, lineWidth: width)
        }
    }
}

// MARK: - Previews

#Preview("Shadows") {
    VStack(spacing: 24) {
        ForEach(
            [
                ("None", AppShadow.none),
                ("Subtle", AppShadow.subtle),
                ("Low", AppShadow.low),
                ("Medium", AppShadow.medium),
                ("High", AppShadow.high)
            ],
            id: \.0
        ) { name, shadow in
            RoundedRectangle(cornerRadius: AppRadius.lg)
                .fill(AppColor.surface)
                .frame(width: 200, height: 60)
                .appShadow(shadow)
                .overlay {
                    Text(name).font(AppFont.caption)
                        .foregroundStyle(AppColor.textSecondary)
                }
        }
    }
    .padding(40)
    .background(AppColor.background)
}
