// SectionHeader — Styled section title with optional trailing accessory.
// Used to label groups of content throughout the app.

import SwiftUI

// MARK: - Section Header

/// A styled section title with optional trailing content.
///
/// Provides consistent typography and spacing for section labels
/// in scrollable content, settings, and dashboard layouts.
///
/// ```swift
/// SectionHeader("Today's Quests") {
///     Pill("3 Left", style: .muted, size: .small)
/// }
///
/// SectionHeader("Settings")
/// ```
public struct SectionHeader<Trailing: View>: View {
    private let title: String
    @ViewBuilder private let trailing: Trailing

    public init(_ title: String, @ViewBuilder trailing: () -> Trailing = { EmptyView() }) {
        self.title = title
        self.trailing = trailing()
    }

    public var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(AppFont.title3)
                .foregroundStyle(AppColor.textPrimary)

            Spacer(minLength: 0)

            trailing
        }
        .padding(.bottom, AppSpacing.xs)
    }
}

// MARK: - Previews

#Preview("Section Headers") {
    VStack(alignment: .leading, spacing: 24) {
        SectionHeader("Today's Quests") {
            Pill("3 Left", style: .muted, size: .small)
        }

        SectionHeader("Your Decks") {
            Button("See All") {}
                .font(AppFont.caption)
                .foregroundStyle(AppColor.secondary)
        }

        SectionHeader("Statistics")
    }
    .padding(AppSpacing.screenPadding)
    .background(AppColor.background)
}
