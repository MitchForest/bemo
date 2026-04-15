// AppFont — Typography scale using SF Rounded for UI and SF Pro for body text.
// SF Rounded gives the friendly, approachable feel; SF Pro keeps body text readable.

import SwiftUI

/// Type scale for the design system.
///
/// Headers and UI elements use SF Rounded for a friendly, Duolingo-like feel.
/// Body text uses the default SF Pro for optimal readability.
/// All semantic sizes respect Dynamic Type scaling.
public enum AppFont {

    // MARK: Display & Titles (SF Rounded)

    /// 34pt black — hero numbers, celebration overlays, big stats.
    public static let display = Font.system(size: 34, weight: .black, design: .rounded)

    /// System large title, bold rounded — primary screen headers.
    public static let largeTitle = Font.system(.largeTitle, design: .rounded, weight: .bold)

    /// System title, bold rounded — section headers, card titles.
    public static let title = Font.system(.title, design: .rounded, weight: .bold)

    /// System title2, bold rounded — secondary headers.
    public static let title2 = Font.system(.title2, design: .rounded, weight: .bold)

    /// System title3, semibold rounded — tertiary headers.
    public static let title3 = Font.system(.title3, design: .rounded, weight: .semibold)

    /// System headline, bold rounded — button labels, list titles.
    public static let headline = Font.system(.headline, design: .rounded, weight: .bold)

    // MARK: Body Text (SF Pro)

    /// System body, regular — primary reading text.
    public static let body = Font.system(.body)

    /// System body, semibold — emphasized body text.
    public static let bodyBold = Font.system(.body, weight: .semibold)

    /// System callout, medium — supporting text, descriptions.
    public static let callout = Font.system(.callout, weight: .medium)

    // MARK: Small Text (SF Rounded)

    /// System caption, medium rounded — labels, badges, metadata.
    public static let caption = Font.system(.caption, design: .rounded, weight: .medium)

    /// System caption2, regular rounded — fine print, timestamps.
    public static let caption2 = Font.system(.caption2, design: .rounded)

    /// 10pt bold rounded — XP counters, micro badges, tiny labels.
    public static let micro = Font.system(size: 10, weight: .bold, design: .rounded)
}
