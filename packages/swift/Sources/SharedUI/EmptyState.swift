// EmptyState — Placeholder view for empty screens and sections.
// Shows an icon, message, and optional action button.

import SwiftUI

// MARK: - Empty State

/// A placeholder for empty screens and sections.
///
/// Displays a large icon, title, subtitle, and optional action button
/// in a centered vertical layout.
///
/// ```swift
/// EmptyState(
///     icon: "tray",
///     title: "No Decks Yet",
///     subtitle: "Create your first deck to start studying.",
///     actionTitle: "Create Deck",
///     action: { showCreate = true }
/// )
/// ```
public struct EmptyState: View {
    private let icon: String
    private let title: String
    private let subtitle: String
    private let actionTitle: String?
    private let action: (() -> Void)?

    public init(
        icon: String,
        title: String,
        subtitle: String,
        actionTitle: String? = nil,
        action: (() -> Void)? = nil
    ) {
        self.icon = icon
        self.title = title
        self.subtitle = subtitle
        self.actionTitle = actionTitle
        self.action = action
    }

    public var body: some View {
        VStack(spacing: AppSpacing.lg) {
            Image(systemName: icon)
                .font(.system(size: 48, weight: .light))
                .foregroundStyle(AppColor.textTertiary)
                .padding(.bottom, AppSpacing.sm)

            VStack(spacing: AppSpacing.xs) {
                Text(title)
                    .font(AppFont.title3)
                    .foregroundStyle(AppColor.textPrimary)
                    .multilineTextAlignment(.center)

                Text(subtitle)
                    .font(AppFont.callout)
                    .foregroundStyle(AppColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 280)
            }

            if let actionTitle, let action {
                RaisedButton(actionTitle, size: .medium, expand: false, action: action)
                    .padding(.top, AppSpacing.sm)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(AppSpacing.huge)
    }
}

// MARK: - Previews

#Preview("Empty States") {
    VStack(spacing: 40) {
        EmptyState(
            icon: "tray",
            title: "No Decks Yet",
            subtitle: "Create your first deck to start studying.",
            actionTitle: "Create Deck"
        ) {}

        Divider()

        EmptyState(
            icon: "clock",
            title: "All Caught Up",
            subtitle: "No cards are due for review right now. Check back later!"
        )
    }
    .background(AppColor.background)
}
