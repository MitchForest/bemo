// RaisedButton — Signature 3D button with depth border effect.
// The defining interactive element of the design system:
// a colored face sits above a darker "depth" strip that peeks out at the bottom,
// creating a tactile, raised appearance. Pressing pushes the face flush with the depth.

import SwiftUI

// MARK: - Variants & Sizes

/// Color variant for buttons throughout the design system.
public enum ButtonVariant: Sendable {
    case primary
    case secondary
    case accent
    case destructive
    case purple

    var faceColor: Color {
        switch self {
        case .primary: AppColor.primary
        case .secondary: AppColor.secondary
        case .accent: AppColor.accent
        case .destructive: AppColor.destructive
        case .purple: AppColor.purple
        }
    }

    var depthColor: Color {
        switch self {
        case .primary: AppColor.primaryDepth
        case .secondary: AppColor.secondaryDepth
        case .accent: AppColor.accentDepth
        case .destructive: AppColor.destructiveDepth
        case .purple: AppColor.purpleDepth
        }
    }

    var labelColor: Color {
        switch self {
        case .accent: AppColor.textPrimary
        default: .white
        }
    }
}

/// Size presets for buttons.
public enum ButtonSize: Sendable {
    case small
    case medium
    case large

    var verticalPadding: CGFloat {
        switch self {
        case .small: 8
        case .medium: 14
        case .large: 18
        }
    }

    var horizontalPadding: CGFloat {
        switch self {
        case .small: 16
        case .medium: 24
        case .large: 28
        }
    }

    var font: Font {
        switch self {
        case .small: AppFont.caption
        case .medium: AppFont.headline
        case .large: AppFont.headline
        }
    }

    var depth: CGFloat {
        switch self {
        case .small: 3
        case .medium: 4
        case .large: 5
        }
    }

    var cornerRadius: CGFloat {
        switch self {
        case .small: AppRadius.md
        case .medium: AppRadius.lg
        case .large: AppRadius.xl
        }
    }

    var iconScale: Image.Scale {
        switch self {
        case .small: .small
        case .medium: .medium
        case .large: .medium
        }
    }
}

// MARK: - Button Style

private struct RaisedButtonBaseStyle: ButtonStyle {
    let variant: ButtonVariant
    let size: ButtonSize
    let expand: Bool

    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        let depth = size.depth
        let radius = size.cornerRadius
        let yOffset = pressed ? depth : 0.0

        configuration.label
            .padding(.horizontal, size.horizontalPadding)
            .padding(.vertical, size.verticalPadding)
            .frame(maxWidth: expand ? .infinity : nil)
            .font(size.font)
            .foregroundStyle(variant.labelColor)
            .offset(y: yOffset)
            .background {
                // Face — directly behind content, moves with press
                RoundedRectangle(cornerRadius: radius)
                    .fill(variant.faceColor)
                    .offset(y: yOffset)
            }
            .background {
                // Depth — always anchored below, peeks out as bottom border
                RoundedRectangle(cornerRadius: radius)
                    .fill(isEnabled ? variant.depthColor : AppColor.disabled)
                    .offset(y: depth)
            }
            .padding(.bottom, depth)
            .opacity(isEnabled ? 1.0 : 0.5)
            .animation(.spring(duration: 0.12, bounce: 0.15), value: pressed)
    }
}

// MARK: - Raised Button

/// A 3D raised button with a colored depth border.
///
/// The signature interactive element of the design system. The button face
/// sits above a darker depth strip; pressing pushes the face down flush.
///
/// ```swift
/// RaisedButton("Start Review", icon: "play.fill") {
///     startReview()
/// }
///
/// RaisedButton("Delete", variant: .destructive, size: .small) {
///     delete()
/// }
/// ```
public struct RaisedButton<Label: View>: View {
    private let variant: ButtonVariant
    private let size: ButtonSize
    private let expand: Bool
    private let isLoading: Bool
    private let action: () -> Void
    @ViewBuilder private let label: Label

    public init(
        variant: ButtonVariant = .primary,
        size: ButtonSize = .medium,
        expand: Bool = true,
        isLoading: Bool = false,
        action: @escaping () -> Void,
        @ViewBuilder label: () -> Label
    ) {
        self.variant = variant
        self.size = size
        self.expand = expand
        self.isLoading = isLoading
        self.action = action
        self.label = label()
    }

    public var body: some View {
        Button(action: action) {
            Group {
                if isLoading {
                    ProgressView()
                        .tint(variant.labelColor)
                } else {
                    label
                }
            }
        }
        .buttonStyle(RaisedButtonBaseStyle(variant: variant, size: size, expand: expand))
        .disabled(isLoading)
    }
}

// MARK: - Text Label Convenience

// Standard button label with optional leading icon.
public struct TextButtonLabel: View { // periphery:ignore
    let title: String
    let icon: String?
    let iconScale: Image.Scale

    public var body: some View {
        HStack(spacing: AppSpacing.sm) {
            if let icon {
                Image(systemName: icon)
                    .imageScale(iconScale)
            }
            Text(title)
        }
    }
}

extension RaisedButton where Label == TextButtonLabel {
    /// Creates a raised button with a text title and optional SF Symbol icon.
    public init(
        _ title: String,
        icon: String? = nil,
        variant: ButtonVariant = .primary,
        size: ButtonSize = .medium,
        expand: Bool = true,
        isLoading: Bool = false,
        action: @escaping () -> Void
    ) {
        self.init(
            variant: variant,
            size: size,
            expand: expand,
            isLoading: isLoading,
            action: action
        ) {
            TextButtonLabel(title: title, icon: icon, iconScale: size.iconScale)
        }
    }
}

// MARK: - Previews

#Preview("Variants") {
    VStack(spacing: 16) {
        RaisedButton("Start Review", icon: "play.fill", variant: .primary) {}
        RaisedButton("Continue", icon: "arrow.right", variant: .secondary) {}
        RaisedButton("Earn XP", icon: "star.fill", variant: .accent) {}
        RaisedButton("Delete Deck", icon: "trash", variant: .destructive) {}
        RaisedButton("Bonus Round", icon: "sparkles", variant: .purple) {}
    }
    .padding(20)
    .background(AppColor.background)
}

#Preview("Sizes") {
    VStack(spacing: 16) {
        RaisedButton("Large Button", size: .large) {}
        RaisedButton("Medium Button", size: .medium) {}
        RaisedButton("Small", size: .small, expand: false) {}
    }
    .padding(20)
    .background(AppColor.background)
}

#Preview("States") {
    VStack(spacing: 16) {
        RaisedButton("Enabled") {}
        RaisedButton("Disabled") {}.disabled(true)
        RaisedButton("Loading", isLoading: true) {}
    }
    .padding(20)
    .background(AppColor.background)
}
