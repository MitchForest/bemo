// AppBackground — Gradient backgrounds for screens and sections.
// Warm, inviting gradients that establish visual hierarchy.

import SwiftUI

// MARK: - Background Style

/// Predefined background gradients for different screen contexts.
enum AppBackgroundStyle: Sendable {
    /// Default warm background for most screens.
    case standard
    /// Celebration/success background with green tint.
    case celebration
    /// Review session background with blue tint.
    case review
    /// XP/rewards background with amber glow.
    case reward
    /// Error/failure background with coral tint.
    case alert
    /// Plain surface color (no gradient).
    case plain
}

// MARK: - Background View

/// A full-screen gradient background for the current context.
///
/// Fills the safe area and provides a smooth gradient
/// from a tinted top to the standard background bottom.
///
/// ```swift
/// ZStack {
///     AppBackground(.standard)
///     // Screen content...
/// }
///
/// SomeView()
///     .appBackground(.celebration)
/// ```
struct AppBackground: View {
    private let style: AppBackgroundStyle

    init(_ style: AppBackgroundStyle = .standard) {
        self.style = style
    }

    var body: some View {
        switch style {
        case .plain:
            AppColor.background.ignoresSafeArea()
        default:
            LinearGradient(
                stops: gradientStops,
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()
        }
    }

    private var gradientStops: [Gradient.Stop] {
        switch style {
        case .standard:
            [
                .init(color: AppColor.background, location: 0),
                .init(color: AppColor.background, location: 1)
            ]
        case .celebration:
            [
                .init(color: AppColor.primaryTint, location: 0),
                .init(color: AppColor.background, location: 0.4)
            ]
        case .review:
            [
                .init(color: AppColor.secondaryTint, location: 0),
                .init(color: AppColor.background, location: 0.35)
            ]
        case .reward:
            [
                .init(color: AppColor.accentTint, location: 0),
                .init(color: AppColor.background, location: 0.4)
            ]
        case .alert:
            [
                .init(color: AppColor.destructiveTint, location: 0),
                .init(color: AppColor.background, location: 0.35)
            ]
        case .plain:
            [.init(color: AppColor.background, location: 0)]
        }
    }
}

// MARK: - Decorative Ring

/// A soft, decorative ring for behind icons and illustrations.
///
/// Creates depth and visual interest in empty areas.
///
/// ```swift
/// ZStack {
///     GlowRing(color: AppColor.accent, size: 200)
///     Image(systemName: "trophy.fill")
///         .font(.system(size: 64))
/// }
/// ```
struct GlowRing: View {
    private let color: Color
    private let size: CGFloat

    init(color: Color = AppColor.primary, size: CGFloat = 120) {
        self.color = color
        self.size = size
    }

    var body: some View {
        Circle()
            .fill(
                RadialGradient(
                    colors: [color.opacity(0.15), color.opacity(0)],
                    center: .center,
                    startRadius: size * 0.2,
                    endRadius: size * 0.5
                )
            )
            .frame(width: size, height: size)
    }
}

// MARK: - Previews

#Preview("Backgrounds") {
    TabView {
        ZStack {
            AppBackground(.standard)
            Text("Standard").font(AppFont.title).foregroundStyle(AppColor.textPrimary)
        }
        .tabItem { Text("Standard") }

        ZStack {
            AppBackground(.celebration)
            VStack(spacing: 16) {
                GlowRing(color: AppColor.primary, size: 160)
                    .overlay {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 64))
                            .foregroundStyle(AppColor.primary)
                    }
                Text("Celebration").font(AppFont.title).foregroundStyle(AppColor.textPrimary)
            }
        }
        .tabItem { Text("Celebrate") }

        ZStack {
            AppBackground(.review)
            Text("Review").font(AppFont.title).foregroundStyle(AppColor.textPrimary)
        }
        .tabItem { Text("Review") }

        ZStack {
            AppBackground(.reward)
            VStack(spacing: 12) {
                GlowRing(color: AppColor.accent, size: 140)
                    .overlay {
                        Image(systemName: "star.fill")
                            .font(.system(size: 48))
                            .foregroundStyle(AppColor.accent)
                    }
                Text("Reward").font(AppFont.title).foregroundStyle(AppColor.textPrimary)
            }
        }
        .tabItem { Text("Reward") }
    }
}
