// AppColor — Semantic color palette with adaptive light/dark mode support.
// Refined Duolingo aesthetic: vibrant accents, warm neutrals, joyful energy.

import SwiftUI

#if canImport(UIKit)
import UIKit
#endif

// MARK: - Hex Color Initializer

extension Color {
    /// Creates a color from a hex integer (e.g., `0xFF0000` for red).
    public init(hex: UInt, opacity: Double = 1.0) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255.0,
            green: Double((hex >> 8) & 0xFF) / 255.0,
            blue: Double(hex & 0xFF) / 255.0,
            opacity: opacity
        )
    }
}

// MARK: - Adaptive Color Helper

#if canImport(UIKit)
private func adaptiveColor(light: UInt, dark: UInt) -> Color {
    Color(uiColor: UIColor { traits in
        let hex = traits.userInterfaceStyle == .dark ? dark : light
        return UIColor(
            red: CGFloat((hex >> 16) & 0xFF) / 255.0,
            green: CGFloat((hex >> 8) & 0xFF) / 255.0,
            blue: CGFloat(hex & 0xFF) / 255.0,
            alpha: 1.0
        )
    })
}
#else
private func adaptiveColor(light: UInt, dark _: UInt) -> Color {
    Color(hex: light)
}
#endif

// MARK: - Color Palette

/// Centralized color definitions for the entire design system.
///
/// All semantic colors adapt between light and dark appearances.
/// Depth colors are used for the raised-button 3D border effect.
/// Tint colors provide subtle fills for backgrounds and badges.
public enum AppColor {

    // MARK: Primary (Green)

    /// Vibrant green for main CTAs, success states, correct answers.
    public static let primary = adaptiveColor(light: 0x58CC02, dark: 0x7EE533)

    /// Darker green for the raised-button depth/shadow border.
    public static let primaryDepth = Color(hex: 0x46A302)

    /// Soft green tint for backgrounds and subtle highlights.
    public static let primaryTint = adaptiveColor(light: 0xDFF7C8, dark: 0x1A3D00)

    // MARK: Secondary (Blue)

    /// Sky blue for secondary actions and informational elements.
    public static let secondary = adaptiveColor(light: 0x1CB0F6, dark: 0x49C5FF)

    /// Darker blue for raised-button depth.
    public static let secondaryDepth = Color(hex: 0x1899D6)

    /// Soft blue tint for backgrounds.
    public static let secondaryTint = adaptiveColor(light: 0xDDF4FF, dark: 0x002C40)

    // MARK: Accent (Amber)

    /// Warm amber for XP, streaks, rewards, and achievements.
    public static let accent = adaptiveColor(light: 0xFF9F1C, dark: 0xFFB940)

    /// Deeper amber for raised-button depth.
    public static let accentDepth = Color(hex: 0xD4820F)

    /// Soft amber tint for backgrounds.
    public static let accentTint = adaptiveColor(light: 0xFFF3D6, dark: 0x3D2500)

    // MARK: Destructive (Coral)

    /// Bright coral for errors, wrong answers, destructive actions.
    public static let destructive = adaptiveColor(light: 0xFF4B4B, dark: 0xFF6B6B)

    /// Deeper coral for raised-button depth.
    public static let destructiveDepth = Color(hex: 0xCC3C3C)

    /// Soft coral tint for error backgrounds.
    public static let destructiveTint = adaptiveColor(light: 0xFFE0E0, dark: 0x3D0A0A)

    // MARK: Purple

    /// Vibrant purple for achievements, specials, bonus content.
    public static let purple = adaptiveColor(light: 0xA855F7, dark: 0xC084FC)

    /// Deeper purple for raised-button depth.
    public static let purpleDepth = Color(hex: 0x8A42CC)

    // MARK: Surfaces

    /// Main app background — warm off-white / deep navy.
    public static let background = adaptiveColor(light: 0xF7F5F0, dark: 0x131320)

    /// Card and container surface.
    public static let surface = adaptiveColor(light: 0xFFFFFF, dark: 0x1E1E32)

    /// Elevated surface for modals and popovers.
    public static let surfaceElevated = adaptiveColor(light: 0xFFFFFF, dark: 0x282845)

    /// Recessed/grouped surface for inset areas.
    public static let surfaceRecessed = adaptiveColor(light: 0xEFEDE7, dark: 0x0D0D1A)

    // MARK: Text

    /// Primary text — high contrast for headings and body.
    public static let textPrimary = adaptiveColor(light: 0x1B1B2F, dark: 0xF0F0F5)

    /// Secondary text — subtitles, descriptions, metadata.
    public static let textSecondary = adaptiveColor(light: 0x6B7280, dark: 0x9CA3AF)

    /// Tertiary text — hints, placeholders, fine print.
    public static let textTertiary = adaptiveColor(light: 0x9CA3AF, dark: 0x6B7280)

    /// Inverse text — white text on colored backgrounds.
    public static let textInverse = Color.white

    // MARK: Borders & Dividers

    /// Standard border for cards and containers.
    public static let border = adaptiveColor(light: 0xE5E2DA, dark: 0x3A3A55)

    /// Subtle border for lightweight separation.
    public static let borderSubtle = adaptiveColor(light: 0xF0EDE5, dark: 0x2A2A42)

    // MARK: States

    /// Disabled element fill.
    public static let disabled = adaptiveColor(light: 0xD4D0C8, dark: 0x3A3A55)

    /// Disabled element text.
    public static let disabledText = adaptiveColor(light: 0x9CA3AF, dark: 0x555570)

    // MARK: Grades (aliases for semantic clarity)

    /// Correct answer feedback.
    public static let gradeCorrect = primary

    /// Incorrect answer feedback.
    public static let gradeIncorrect = destructive
}
