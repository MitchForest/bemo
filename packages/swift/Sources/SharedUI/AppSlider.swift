// AppSlider — Custom slider with track, fill, and value label.
// Styled to match the design system with rounded aesthetic.

import SwiftUI

// MARK: - App Slider

/// A labeled slider with a filled track and optional value display.
///
/// ```swift
/// AppSlider(
///     "Daily Goal",
///     value: $dailyGoal,
///     range: 5...100,
///     step: 5,
///     valueLabel: "\(Int(dailyGoal)) XP"
/// )
/// ```
public struct AppSlider: View {
    private let label: String
    private let value: Binding<Double>
    private let range: ClosedRange<Double>
    private let step: Double?
    private let valueLabel: String?
    private let tint: Color

    public init(
        _ label: String,
        value: Binding<Double>,
        range: ClosedRange<Double>,
        step: Double? = nil,
        valueLabel: String? = nil,
        tint: Color = AppColor.primary
    ) {
        self.label = label
        self.value = value
        self.range = range
        self.step = step
        self.valueLabel = valueLabel
        self.tint = tint
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.sm) {
            HStack {
                Text(label)
                    .font(AppFont.bodyBold)
                    .foregroundStyle(AppColor.textPrimary)

                Spacer()

                if let valueLabel {
                    Text(valueLabel)
                        .font(AppFont.headline)
                        .foregroundStyle(tint)
                        .monospacedDigit()
                        .contentTransition(.numericText(value: value.wrappedValue))
                        .animation(.spring(duration: 0.2), value: value.wrappedValue)
                }
            }

            sliderView
        }
    }

    @ViewBuilder
    private var sliderView: some View {
        if let step {
            Slider(value: value, in: range, step: step)
                .tint(tint)
        } else {
            Slider(value: value, in: range)
                .tint(tint)
        }
    }
}

// MARK: - Previews

#Preview("Sliders") {
    VStack(spacing: 24) {
        AppSlider(
            "Daily Goal",
            value: .constant(15),
            range: 5...100,
            step: 5,
            valueLabel: "15 XP",
            tint: AppColor.accent
        )

        AppSlider(
            "Session Length",
            value: .constant(10),
            range: 5...30,
            step: 1,
            valueLabel: "10 min",
            tint: AppColor.secondary
        )

        AppSlider(
            "Fuzzy Match Threshold",
            value: .constant(0.7),
            range: 0.5...1.0,
            valueLabel: "70%"
        )
    }
    .padding(AppSpacing.screenPadding)
    .cardStyle()
    .padding(AppSpacing.screenPadding)
    .background(AppColor.background)
}
