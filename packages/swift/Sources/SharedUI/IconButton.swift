// IconButton — Circular SF Symbol button for compact actions.
// Supports filled, tinted, and plain styles at multiple sizes.

import SwiftUI

// MARK: - Icon Button Variant

/// Visual style for icon buttons.
enum IconButtonVariant: Sendable {
    /// Solid fill with the variant color and white icon.
    case filled(ButtonVariant)
    /// Subtle tinted background with colored icon.
    case tinted(ButtonVariant)
    /// No background, just the icon in a color.
    case plain(ButtonVariant)
    /// Neutral surface background with primary text icon.
    case surface
}

// MARK: - Icon Button Size

/// Size presets for icon buttons.
enum IconButtonSize: Sendable {
    /// 32pt circle — compact, inline actions.
    case small
    /// 40pt circle — standard actions.
    case medium
    /// 48pt circle — prominent actions.
    case large

    var dimension: CGFloat {
        switch self {
        case .small: 32
        case .medium: 40
        case .large: 48
        }
    }

    var iconFont: Font {
        switch self {
        case .small: .system(size: 13, weight: .semibold)
        case .medium: .system(size: 16, weight: .semibold)
        case .large: .system(size: 20, weight: .semibold)
        }
    }
}

// MARK: - Icon Button

/// A circular button displaying an SF Symbol.
///
/// Designed for compact actions in toolbars, cards, and list rows.
/// Supports filled, tinted, plain, and surface visual styles.
///
/// ```swift
/// IconButton("xmark", variant: .surface, size: .small) {
///     dismiss()
/// }
///
/// IconButton("plus", variant: .filled(.primary)) {
///     addItem()
/// }
/// ```
struct IconButton: View {
    private let symbol: String
    private let variant: IconButtonVariant
    private let size: IconButtonSize
    private let action: () -> Void

    @Environment(\.isEnabled) private var isEnabled

    init(
        _ symbol: String,
        variant: IconButtonVariant = .surface,
        size: IconButtonSize = .medium,
        action: @escaping () -> Void
    ) {
        self.symbol = symbol
        self.variant = variant
        self.size = size
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(size.iconFont)
                .foregroundStyle(iconColor)
                .frame(width: size.dimension, height: size.dimension)
                .background {
                    Circle().fill(backgroundColor)
                }
                .overlay {
                    if hasBorder {
                        Circle().strokeBorder(AppColor.border, lineWidth: 1)
                    }
                }
        }
        .buttonStyle(IconPressStyle())
        .opacity(isEnabled ? 1.0 : 0.5)
    }

    private var iconColor: Color {
        switch variant {
        case .filled: .white
        case .tinted(let variant): variant.faceColor
        case .plain(let variant): variant.faceColor
        case .surface: AppColor.textPrimary
        }
    }

    private var backgroundColor: Color {
        switch variant {
        case .filled(let variant): variant.faceColor
        case .tinted(let variant): variant.faceColor.opacity(0.12)
        case .plain: .clear
        case .surface: AppColor.surfaceRecessed
        }
    }

    private var hasBorder: Bool {
        switch variant {
        case .surface: true
        default: false
        }
    }
}

// MARK: - Press Style

private struct IconPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.88 : 1.0)
            .opacity(configuration.isPressed ? 0.7 : 1.0)
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}

// MARK: - Icon Badge (Decorative, non-interactive)

/// A decorative icon in a tinted circle — for list rows, stat cards, etc.
///
/// Unlike `IconButton`, this is not interactive. It's a visual element
/// that displays an SF Symbol in a consistently styled colored circle.
///
/// ```swift
/// IconBadge("flame.fill", color: .accent, size: 36)
/// ```
struct IconBadge: View {
    private let symbol: String
    private let color: Color
    private let size: CGFloat

    init(_ symbol: String, color: Color = AppColor.primary, size: CGFloat = 40) {
        self.symbol = symbol
        self.color = color
        self.size = size
    }

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.42, weight: .semibold))
            .foregroundStyle(color)
            .frame(width: size, height: size)
            .background(color.opacity(0.12), in: Circle())
    }
}

// MARK: - Previews

#Preview("Icon Buttons") {
    VStack(spacing: 20) {
        HStack(spacing: 16) {
            IconButton("xmark", variant: .surface, size: .small) {}
            IconButton("plus", variant: .surface) {}
            IconButton("gear", variant: .surface, size: .large) {}
        }

        HStack(spacing: 16) {
            IconButton("play.fill", variant: .filled(.primary)) {}
            IconButton("heart.fill", variant: .filled(.destructive)) {}
            IconButton("star.fill", variant: .filled(.accent)) {}
        }

        HStack(spacing: 16) {
            IconButton("pencil", variant: .tinted(.secondary)) {}
            IconButton("trash", variant: .tinted(.destructive)) {}
            IconButton("sparkles", variant: .tinted(.purple)) {}
        }

        HStack(spacing: 16) {
            IconButton("square.and.arrow.up", variant: .plain(.secondary)) {}
            IconButton("ellipsis", variant: .plain(.primary)) {}
        }
    }
    .padding(20)
    .background(AppColor.background)
}

#Preview("Icon Badges") {
    HStack(spacing: 16) {
        IconBadge("flame.fill", color: AppColor.accent)
        IconBadge("book.fill", color: AppColor.secondary)
        IconBadge("checkmark", color: AppColor.primary)
        IconBadge("star.fill", color: AppColor.purple, size: 48)
    }
    .padding(20)
    .background(AppColor.background)
}
