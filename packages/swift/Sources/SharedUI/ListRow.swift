// ListRow — Styled list item with icon badge, title/subtitle, and trailing content.
// Consistent layout for all list-based interfaces.

import SwiftUI

// MARK: - List Row

/// A styled list row with an optional leading icon, title/subtitle, and trailing content.
///
/// Provides consistent horizontal layout and spacing for list-based screens.
/// Combine with `ContentCard` and `AppDivider` for complete list sections.
///
/// ```swift
/// ListRow(icon: "book.fill", iconColor: AppColor.secondary, title: "Vocabulary") {
///     Text("42 cards")
///         .font(AppFont.caption)
///         .foregroundStyle(AppColor.textSecondary)
/// }
///
/// ListRow(title: "Daily Goal", subtitle: "How much XP per day") {
///     Text("15 XP").font(AppFont.headline).foregroundStyle(AppColor.accent)
/// }
/// ```
public struct ListRow<Trailing: View>: View {
    private let icon: String?
    private let iconColor: Color
    private let title: String
    private let subtitle: String?
    @ViewBuilder private let trailing: Trailing

    public init(
        icon: String? = nil,
        iconColor: Color = AppColor.primary,
        title: String,
        subtitle: String? = nil,
        @ViewBuilder trailing: () -> Trailing = { EmptyView() }
    ) {
        self.icon = icon
        self.iconColor = iconColor
        self.title = title
        self.subtitle = subtitle
        self.trailing = trailing()
    }

    public var body: some View {
        HStack(spacing: AppSpacing.md) {
            if let icon {
                IconBadge(icon, color: iconColor, size: 40)
            }

            VStack(alignment: .leading, spacing: AppSpacing.xxxs) {
                Text(title)
                    .font(AppFont.body)
                    .foregroundStyle(AppColor.textPrimary)

                if let subtitle {
                    Text(subtitle)
                        .font(AppFont.caption)
                        .foregroundStyle(AppColor.textSecondary)
                }
            }

            Spacer(minLength: 0)

            trailing
        }
        .padding(.vertical, AppSpacing.sm)
        .contentShape(Rectangle())
    }
}

// MARK: - Tappable List Row

/// A list row wrapped in a button for navigation or actions.
///
/// Includes a chevron indicator by default and the standard press effect.
///
/// ```swift
/// TappableListRow(icon: "folder.fill", iconColor: AppColor.accent, title: "My Decks") {
///     navigateToDecks()
/// }
/// ```
struct TappableListRow: View {
    private let icon: String?
    private let iconColor: Color
    private let title: String
    private let subtitle: String?
    private let showChevron: Bool
    private let action: () -> Void

    init(
        icon: String? = nil,
        iconColor: Color = AppColor.primary,
        title: String,
        subtitle: String? = nil,
        showChevron: Bool = true,
        action: @escaping () -> Void
    ) {
        self.icon = icon
        self.iconColor = iconColor
        self.title = title
        self.subtitle = subtitle
        self.showChevron = showChevron
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            ListRow(icon: icon, iconColor: iconColor, title: title, subtitle: subtitle) {
                if showChevron {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(AppColor.textTertiary)
                }
            }
        }
        .buttonStyle(ListRowPressStyle())
    }
}

// MARK: - Press Style

private struct ListRowPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(
                configuration.isPressed
                    ? AppColor.surfaceRecessed
                    : Color.clear,
                in: RoundedRectangle(cornerRadius: AppRadius.sm)
            )
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}

// MARK: - App Divider

/// A styled divider matching the design system.
///
/// Optionally indented to align with content after an icon badge.
public struct AppDivider: View {
    private let indented: Bool

    public init(indented: Bool = false) {
        self.indented = indented
    }

    public var body: some View {
        Rectangle()
            .fill(AppColor.border)
            .frame(height: 1)
            .padding(.leading, indented ? 56 : 0)
    }
}

// MARK: - Previews

#Preview("List Rows") {
    ContentCard(padding: 0) {
        VStack(spacing: 0) {
            ListRow(
                icon: "book.fill",
                iconColor: AppColor.secondary,
                title: "Vocabulary",
                subtitle: "English Tier 2 words"
            ) {
                Pill("42", style: .muted, size: .small)
            }
            .padding(.horizontal, AppSpacing.cardPadding)

            AppDivider(indented: true).padding(.horizontal, AppSpacing.cardPadding)

            ListRow(
                icon: "number",
                iconColor: AppColor.accent,
                title: "Math Facts",
                subtitle: "Times tables 1-12"
            ) {
                Pill("120", style: .muted, size: .small)
            }
            .padding(.horizontal, AppSpacing.cardPadding)

            AppDivider(indented: true).padding(.horizontal, AppSpacing.cardPadding)

            TappableListRow(
                icon: "plus.circle.fill",
                iconColor: AppColor.primary,
                title: "Create New Deck"
            ) {}
            .padding(.horizontal, AppSpacing.cardPadding)
        }
        .padding(.vertical, AppSpacing.sm)
    }
    .padding(AppSpacing.screenPadding)
    .background(AppColor.background)
}
