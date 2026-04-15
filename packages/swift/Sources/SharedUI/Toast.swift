// Toast — Slide-in notification for transient feedback.
// Success, error, and info variants with auto-dismiss.

import SwiftUI

// MARK: - Toast Style

/// Visual style for toast notifications.
public enum ToastStyle: Sendable {
    case success
    case error
    case info
    case custom(icon: String, color: Color)

    var icon: String {
        switch self {
        case .success: "checkmark.circle.fill"
        case .error: "exclamationmark.circle.fill"
        case .info: "info.circle.fill"
        case .custom(let icon, _): icon
        }
    }

    var color: Color {
        switch self {
        case .success: AppColor.primary
        case .error: AppColor.destructive
        case .info: AppColor.secondary
        case .custom(_, let color): color
        }
    }

    var tint: Color {
        switch self {
        case .success: AppColor.primaryTint
        case .error: AppColor.destructiveTint
        case .info: AppColor.secondaryTint
        case .custom(_, let color): color.opacity(0.12)
        }
    }
}

// MARK: - Toast Data

/// Data model for a toast notification.
public struct ToastData: Equatable, Sendable {
    public let id = UUID()
    public let message: String
    public let style: ToastStyle

    public init(message: String, style: ToastStyle = .info) {
        self.message = message
        self.style = style
    }

    public static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.id == rhs.id
    }
}

// MARK: - Toast View

/// A slide-in notification banner for transient feedback.
///
/// Appears at the top of the screen with an icon and message,
/// then auto-dismisses after a short delay.
///
/// Use the `.toast()` modifier on a container view for easiest integration:
///
/// ```swift
/// ContentView()
///     .toast(item: $currentToast)
/// ```
struct ToastView: View {
    let data: ToastData
    let onDismiss: () -> Void

    @State private var isVisible = false

    init(data: ToastData, onDismiss: @escaping () -> Void) {
        self.data = data
        self.onDismiss = onDismiss
    }

    var body: some View {
        HStack(spacing: AppSpacing.md) {
            Image(systemName: data.style.icon)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(data.style.color)

            Text(data.message)
                .font(AppFont.bodyBold)
                .foregroundStyle(AppColor.textPrimary)
                .lineLimit(2)

            Spacer(minLength: 0)

            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(AppColor.textTertiary)
                    .frame(width: 24, height: 24)
            }
        }
        .padding(.horizontal, AppSpacing.lg)
        .padding(.vertical, AppSpacing.md)
        .background(data.style.tint, in: RoundedRectangle(cornerRadius: AppRadius.lg))
        .overlay {
            RoundedRectangle(cornerRadius: AppRadius.lg)
                .strokeBorder(data.style.color.opacity(0.3), lineWidth: 1)
        }
        .padding(.horizontal, AppSpacing.screenPadding)
        .offset(y: isVisible ? 0 : -80)
        .opacity(isVisible ? 1 : 0)
        .onAppear {
            withAnimation(.spring(duration: 0.4, bounce: 0.2)) {
                isVisible = true
            }
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(3))
                dismiss()
            }
        }
    }

    private func dismiss() {
        withAnimation(.easeIn(duration: 0.2)) {
            isVisible = false
        }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(200))
            onDismiss()
        }
    }
}

// MARK: - Toast Modifier

/// Presents a toast notification when the bound item is non-nil.
struct ToastModifier: ViewModifier {
    @Binding var item: ToastData?

    func body(content: Content) -> some View {
        content.overlay(alignment: .top) {
            if let data = item {
                ToastView(data: data) {
                    item = nil
                }
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
    }
}

extension View {
    /// Presents a toast notification when the bound item is non-nil.
    public func toast(item: Binding<ToastData?>) -> some View {
        modifier(ToastModifier(item: item))
    }
}

// MARK: - Previews

#Preview("Toasts") {
    VStack(spacing: 12) {
        ToastView(data: ToastData(message: "Card saved successfully!", style: .success)) {}
        ToastView(data: ToastData(message: "Could not connect to server", style: .error)) {}
        ToastView(data: ToastData(message: "New cards available for review", style: .info)) {}
    }
    .padding(.top, 40)
    .frame(maxHeight: .infinity, alignment: .top)
    .background(AppColor.background)
}
