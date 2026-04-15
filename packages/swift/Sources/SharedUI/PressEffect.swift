// PressEffect — Reusable press animation modifier for interactive elements.
// Provides consistent "tapped" feedback across non-button interactive views.

import SwiftUI

// MARK: - Press Effect Modifier

/// Adds a press-down scale and opacity effect to any view.
///
/// Useful for tappable cards, list items, and custom interactive elements
/// that aren't wrapped in a Button.
///
/// ```swift
/// SomeCard()
///     .pressEffect()
///     .onTapGesture { doSomething() }
/// ```
struct PressEffectModifier: ViewModifier {
    let scale: CGFloat
    let opacity: Double

    @State private var isPressed = false

    func body(content: Content) -> some View {
        content
            .scaleEffect(isPressed ? scale : 1.0)
            .opacity(isPressed ? opacity : 1.0)
            .animation(.easeOut(duration: 0.1), value: isPressed)
            .simultaneousGesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in isPressed = true }
                    .onEnded { _ in isPressed = false }
            )
    }
}

extension View {
    /// Adds a press-down animation when the view is touched.
    public func pressEffect(scale: CGFloat = 0.97, opacity: Double = 0.8) -> some View {
        modifier(PressEffectModifier(scale: scale, opacity: opacity))
    }
}

// MARK: - Previews

#Preview("Effects") {
    VStack(spacing: 24) {
        RoundedRectangle(cornerRadius: AppRadius.lg)
            .fill(AppColor.surface)
            .frame(height: 100)
            .appBorder()
            .overlay { Text("Press Me").font(AppFont.headline) }
            .pressEffect()

        Text("Tap changes value")
            .font(AppFont.title)
            .foregroundStyle(AppColor.textPrimary)
    }
    .padding(20)
    .background(AppColor.background)
}
