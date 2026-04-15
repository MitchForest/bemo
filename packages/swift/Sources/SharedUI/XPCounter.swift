// XPCounter — Animated XP display that ticks up on value changes.
// Live feedback during review sessions and on the home screen.

import SwiftUI

// MARK: - XP Counter

/// Displays an XP value with a star icon and animated counting effect.
///
/// When the value increases, the display animates through intermediate
/// values for satisfying visual feedback during review sessions.
///
/// ```swift
/// XPCounter(value: 12.5)
/// XPCounter(value: 42, style: .hero)
/// ```
public struct XPCounter: View {
    private let value: Double
    private let style: Style

    @State private var displayValue: Double = 0
    @State private var isAnimating = false

    public init(value: Double, style: Style = .standard) {
        self.value = value
        self.style = style
    }

    public var body: some View {
        HStack(spacing: style.iconSpacing) {
            Image(systemName: "star.fill")
                .font(.system(size: style.iconSize, weight: .bold))
                .foregroundStyle(AppColor.accent)
                .symbolEffect(.bounce, value: isAnimating)

            Text(formattedValue)
                .font(style.font)
                .foregroundStyle(AppColor.textPrimary)
                .contentTransition(.numericText(value: displayValue))
                .monospacedDigit()

            if style.showLabel {
                Text("XP")
                    .font(AppFont.caption)
                    .foregroundStyle(AppColor.textSecondary)
            }
        }
        .onAppear { displayValue = value }
        .onChange(of: value) { _, newValue in
            isAnimating = true
            withAnimation(.spring(duration: 0.4, bounce: 0.2)) {
                displayValue = newValue
            }
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(400))
                isAnimating = false
            }
        }
    }

    private var formattedValue: String {
        if displayValue.truncatingRemainder(dividingBy: 1) == 0 {
            return String(format: "%.0f", displayValue)
        } else {
            return String(format: "%.1f", displayValue)
        }
    }
}

// MARK: - Style

extension XPCounter {
    /// Size and layout style for the XP counter.
    public enum Style: Sendable {
        /// Compact inline style.
        case compact
        /// Standard style with XP label.
        case standard
        /// Large hero display for celebrations.
        case hero

        var iconSize: CGFloat {
            switch self {
            case .compact: 12
            case .standard: 16
            case .hero: 28
            }
        }

        var font: Font {
            switch self {
            case .compact: AppFont.headline
            case .standard: AppFont.title3
            case .hero: AppFont.display
            }
        }

        var iconSpacing: CGFloat {
            switch self {
            case .compact: 3
            case .standard: 4
            case .hero: 8
            }
        }

        var showLabel: Bool {
            switch self {
            case .compact: false
            case .standard: true
            case .hero: true
            }
        }
    }
}

// MARK: - Previews

#Preview("XP Counter") {
    VStack(spacing: 24) {
        XPCounter(value: 12.5, style: .compact)
        XPCounter(value: 42, style: .standard)
        XPCounter(value: 1248, style: .hero)
    }
    .padding(20)
    .background(AppColor.background)
}
