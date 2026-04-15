// GhostButton — Outlined/bordered button for secondary actions.
// No fill by default; fills with a subtle tint on press.

import SwiftUI

// MARK: - Button Style

private struct GhostButtonBaseStyle: ButtonStyle {
    let variant: ButtonVariant
    let size: ButtonSize
    let expand: Bool

    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        let radius = size.cornerRadius

        configuration.label
            .padding(.horizontal, size.horizontalPadding)
            .padding(.vertical, size.verticalPadding)
            .frame(maxWidth: expand ? .infinity : nil)
            .font(size.font)
            .foregroundStyle(isEnabled ? variant.faceColor : AppColor.disabledText)
            .background {
                RoundedRectangle(cornerRadius: radius)
                    .fill(pressed ? variant.faceColor.opacity(0.10) : Color.clear)
            }
            .overlay {
                RoundedRectangle(cornerRadius: radius)
                    .strokeBorder(
                        isEnabled ? variant.faceColor : AppColor.disabled,
                        lineWidth: 2
                    )
            }
            .opacity(isEnabled ? 1.0 : 0.6)
            .scaleEffect(pressed ? 0.97 : 1.0)
            .animation(.easeOut(duration: 0.1), value: pressed)
    }
}

// MARK: - Ghost Button

/// An outlined button for secondary and tertiary actions.
///
/// Uses a border in the variant color with no fill. Pressing fills
/// with a subtle tint and scales down slightly.
///
/// ```swift
/// GhostButton("Cancel", variant: .secondary) {
///     dismiss()
/// }
/// ```
public struct GhostButton<Label: View>: View {
    private let variant: ButtonVariant
    private let size: ButtonSize
    private let expand: Bool
    private let action: () -> Void
    @ViewBuilder private let label: Label

    public init(
        variant: ButtonVariant = .primary,
        size: ButtonSize = .medium,
        expand: Bool = true,
        action: @escaping () -> Void,
        @ViewBuilder label: () -> Label
    ) {
        self.variant = variant
        self.size = size
        self.expand = expand
        self.action = action
        self.label = label()
    }

    public var body: some View {
        Button(action: action) {
            label
        }
        .buttonStyle(GhostButtonBaseStyle(variant: variant, size: size, expand: expand))
    }
}

// MARK: - Text Convenience

extension GhostButton where Label == TextButtonLabel {
    /// Creates a ghost button with a text title and optional SF Symbol icon.
    public init(
        _ title: String,
        icon: String? = nil,
        variant: ButtonVariant = .primary,
        size: ButtonSize = .medium,
        expand: Bool = true,
        action: @escaping () -> Void
    ) {
        self.init(variant: variant, size: size, expand: expand, action: action) {
            TextButtonLabel(title: title, icon: icon, iconScale: size.iconScale)
        }
    }
}

// MARK: - Previews

#Preview("Ghost Buttons") {
    VStack(spacing: 16) {
        GhostButton("Primary Ghost", icon: "arrow.right", variant: .primary) {}
        GhostButton("Secondary Ghost", variant: .secondary) {}
        GhostButton("Accent Ghost", variant: .accent) {}
        GhostButton("Destructive Ghost", icon: "trash", variant: .destructive) {}
        GhostButton("Disabled", variant: .primary) {}.disabled(true)
        HStack(spacing: 12) {
            GhostButton("Small", variant: .secondary, size: .small, expand: false) {}
            GhostButton("Medium", variant: .secondary, expand: false) {}
        }
    }
    .padding(20)
    .background(AppColor.background)
}
