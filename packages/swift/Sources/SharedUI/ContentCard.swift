// ContentCard — Rounded card container with optional border and shadow.
// The foundational container for all card-based layouts.

import SwiftUI

// MARK: - Content Card

/// A rounded container with surface fill, optional border, and shadow.
///
/// Use as the standard wrapper for any card-based content — deck cards,
/// stat panels, settings groups, review results.
///
/// ```swift
/// ContentCard {
///     Text("Deck content here")
/// }
///
/// ContentCard(shadow: .medium, bordered: false) {
///     VStack { ... }
/// }
/// ```
public struct ContentCard<Content: View>: View {
    private let padding: CGFloat
    private let radius: CGFloat
    private let shadow: AppShadow
    private let bordered: Bool
    @ViewBuilder private let content: Content

    public init(
        padding: CGFloat = AppSpacing.cardPadding,
        radius: CGFloat = AppRadius.xl,
        shadow: AppShadow = .low,
        bordered: Bool = true,
        @ViewBuilder content: () -> Content
    ) {
        self.padding = padding
        self.radius = radius
        self.shadow = shadow
        self.bordered = bordered
        self.content = content()
    }

    public var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(AppColor.surface, in: RoundedRectangle(cornerRadius: radius))
            .overlay {
                if bordered {
                    RoundedRectangle(cornerRadius: radius)
                        .strokeBorder(AppColor.border, lineWidth: 1)
                }
            }
            .appShadow(shadow)
    }
}

// MARK: - Card View Modifier

/// Applies the standard card treatment to any view.
///
/// Equivalent to wrapping in `ContentCard` but usable as a modifier
/// on existing view hierarchies.
///
/// ```swift
/// VStack { ... }
///     .cardStyle()
/// ```
struct CardStyleModifier: ViewModifier {
    let padding: CGFloat
    let radius: CGFloat
    let shadow: AppShadow
    let bordered: Bool

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(AppColor.surface, in: RoundedRectangle(cornerRadius: radius))
            .overlay {
                if bordered {
                    RoundedRectangle(cornerRadius: radius)
                        .strokeBorder(AppColor.border, lineWidth: 1)
                }
            }
            .appShadow(shadow)
    }
}

extension View {
    /// Applies the standard card treatment to this view.
    public func cardStyle(
        padding: CGFloat = AppSpacing.cardPadding,
        radius: CGFloat = AppRadius.xl,
        shadow: AppShadow = .low,
        bordered: Bool = true
    ) -> some View {
        modifier(CardStyleModifier(
            padding: padding,
            radius: radius,
            shadow: shadow,
            bordered: bordered
        ))
    }
}

// MARK: - Previews

#Preview("Content Cards") {
    VStack(spacing: 16) {
        ContentCard {
            VStack(alignment: .leading, spacing: 8) {
                Text("Default Card")
                    .font(AppFont.headline)
                    .foregroundStyle(AppColor.textPrimary)
                Text("With border and low shadow")
                    .font(AppFont.callout)
                    .foregroundStyle(AppColor.textSecondary)
            }
        }

        ContentCard(shadow: .medium, bordered: false) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Shadow Only")
                    .font(AppFont.headline)
                    .foregroundStyle(AppColor.textPrimary)
                Text("No border, medium shadow")
                    .font(AppFont.callout)
                    .foregroundStyle(AppColor.textSecondary)
            }
        }

        ContentCard(shadow: .none) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Border Only")
                    .font(AppFont.headline)
                    .foregroundStyle(AppColor.textPrimary)
                Text("No shadow, just border")
                    .font(AppFont.callout)
                    .foregroundStyle(AppColor.textSecondary)
            }
        }
    }
    .padding(AppSpacing.screenPadding)
    .background(AppColor.background)
}
