// AppSpacing — Consistent spacing scale and layout constants.
// Every margin, padding, and gap in the app references these values.

import SwiftUI

/// Spacing scale and layout constants for the design system.
///
/// Use the named scale (`sm`, `md`, `lg`, etc.) for all padding, margins,
/// and gaps. Use the layout constants for recurring structural values.
public enum AppSpacing {

    // MARK: Scale

    /// 2pt — hairline separations, icon-to-text micro gaps.
    public static let xxxs: CGFloat = 2

    /// 4pt — tight padding, inner component gaps.
    public static let xxs: CGFloat = 4

    /// 6pt — small icon margins, compact gaps.
    public static let xs: CGFloat = 6

    /// 8pt — standard small gap between related elements.
    public static let sm: CGFloat = 8

    /// 12pt — medium gap, default padding within components.
    public static let md: CGFloat = 12

    /// 16pt — standard padding, card insets.
    public static let lg: CGFloat = 16

    /// 20pt — generous padding, screen edge insets.
    public static let xl: CGFloat = 20

    /// 24pt — large gaps between sections.
    public static let xxl: CGFloat = 24

    /// 40pt — hero spacing, top-of-screen breathing room.
    public static let huge: CGFloat = 40

    // MARK: Layout Constants

    /// Standard horizontal inset for screen content.
    public static let screenPadding: CGFloat = 20

    /// Standard inset inside cards and containers.
    public static let cardPadding: CGFloat = 16

    // MARK: Component Sizes

    /// Small icon size (inline, badges).
    public static let iconSmall: CGFloat = 20

    /// Medium icon size (list rows, buttons).
    public static let iconMedium: CGFloat = 24

    /// Large icon size (feature icons, empty states).
    public static let iconLarge: CGFloat = 32

}
