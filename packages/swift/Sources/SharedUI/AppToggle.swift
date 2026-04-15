// AppToggle — Custom toggle switch styled to match the design system.
// Uses the primary color when on, with a smooth animation.

import SwiftUI

// MARK: - Toggle Style

/// A toggle style matching the app's design language.
///
/// Renders a capsule-shaped track with a circular thumb.
/// Uses the primary green when on, neutral gray when off.
struct AppToggleStyle: ToggleStyle {
    var tint: Color

    init(tint: Color = AppColor.primary) {
        self.tint = tint
    }

    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: AppSpacing.md) {
            configuration.label
                .font(AppFont.body)
                .foregroundStyle(AppColor.textPrimary)

            Spacer()

            toggleTrack(isOn: configuration.isOn)
                .onTapGesture {
                    withAnimation(.spring(duration: 0.25, bounce: 0.2)) {
                        configuration.isOn.toggle()
                    }
                }
        }
    }

    private func toggleTrack(isOn: Bool) -> some View {
        ZStack(alignment: isOn ? .trailing : .leading) {
            Capsule()
                .fill(isOn ? tint : AppColor.disabled)
                .frame(width: 50, height: 30)

            Circle()
                .fill(.white)
                .frame(width: 26, height: 26)
                .padding(2)
                .appShadow(.subtle)
        }
    }
}

// MARK: - App Toggle (Convenience View)

/// A labeled toggle pre-styled with the app's design system.
///
/// ```swift
/// AppToggle("Auto-play audio", isOn: $autoPlay)
/// AppToggle("Handwriting mode", icon: "pencil.tip", isOn: $handwriting)
/// ```
struct AppToggle: View {
    private let title: String
    private let subtitle: String?
    private let icon: String?
    private let isOn: Binding<Bool>
    private let tint: Color

    init(
        _ title: String,
        subtitle: String? = nil,
        icon: String? = nil,
        isOn: Binding<Bool>,
        tint: Color = AppColor.primary
    ) {
        self.title = title
        self.subtitle = subtitle
        self.icon = icon
        self.isOn = isOn
        self.tint = tint
    }

    var body: some View {
        Toggle(isOn: isOn) {
            HStack(spacing: AppSpacing.md) {
                if let icon {
                    IconBadge(icon, color: tint, size: 36)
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
            }
        }
        .toggleStyle(AppToggleStyle(tint: tint))
    }
}

// MARK: - Previews

#Preview("Toggles") {
    VStack(spacing: 0) {
        AppToggle("Auto-play audio", icon: "speaker.wave.2.fill", isOn: .constant(true))
            .padding(AppSpacing.cardPadding)

        Divider().padding(.leading, 68)

        AppToggle(
            "Handwriting mode",
            subtitle: "Default to Apple Pencil input",
            icon: "pencil.tip",
            isOn: .constant(false)
        )
        .padding(AppSpacing.cardPadding)

        Divider().padding(.leading, 68)

        AppToggle("Strict grading", icon: "checkmark.shield", isOn: .constant(true), tint: AppColor.accent)
            .padding(AppSpacing.cardPadding)
    }
    .cardStyle()
    .padding(AppSpacing.screenPadding)
    .background(AppColor.background)
}
