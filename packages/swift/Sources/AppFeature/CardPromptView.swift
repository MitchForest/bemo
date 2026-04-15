import Core
import SharedUI
import SwiftUI

/// Renders the prompt side of a review card: text fields, audio icons, images.
struct CardPromptView: View {
    let items: [PromptItem]
    let templateName: String
    var isTTSPlaying: Bool = false
    var onPlayAudio: ((String) -> Void)?
    var onStopAudio: (() -> Void)?

    var body: some View {
        VStack(spacing: AppSpacing.lg) {
            Pill(templateName, icon: "square.stack", style: .tinted(.secondary), size: .small)

            ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                promptItemView(item)
            }
        }
        .padding(AppSpacing.xl)
    }

    @ViewBuilder
    private func promptItemView(_ item: PromptItem) -> some View {
        switch item.modality {
        case .text:
            VStack(alignment: .leading, spacing: AppSpacing.xs) {
                Text(item.label.capitalized)
                    .font(AppFont.caption)
                    .foregroundStyle(AppColor.textTertiary)
                Text(item.value)
                    .font(item.label == "definition" || item.label == "problem" ? AppFont.title2 : AppFont.body)
                    .foregroundStyle(AppColor.textPrimary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

        case .audio:
            Button {
                if isTTSPlaying {
                    onStopAudio?()
                } else {
                    onPlayAudio?(item.value)
                }
            } label: {
                HStack(spacing: AppSpacing.sm) {
                    Image(systemName: isTTSPlaying ? "stop.fill" : "speaker.wave.2.fill")
                        .font(.system(size: AppSpacing.iconMedium))
                        .foregroundStyle(AppColor.secondary)
                    Text(isTTSPlaying ? "Stop" : "Listen")
                        .font(AppFont.caption)
                        .foregroundStyle(AppColor.textSecondary)
                }
            }
            .buttonStyle(.plain)
            .frame(maxWidth: .infinity, alignment: .leading)

        case .image:
            RoundedRectangle(cornerRadius: 12)
                .fill(AppColor.surfaceRecessed)
                .frame(height: 120)
                .overlay {
                    Image(systemName: "photo")
                        .font(.system(size: AppSpacing.iconLarge))
                        .foregroundStyle(AppColor.textTertiary)
                }
        }
    }
}
