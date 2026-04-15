import SharedUI
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// The speak response area shown during review for `.speak` cards.
///
/// Shows a record button that toggles between idle, recording, and evaluating
/// states. Live transcription appears below the button as the user speaks.
struct SpeakResponseView: View {
    let isRecording: Bool
    let isEvaluating: Bool
    let recognizedText: String?
    let permissionDenied: Bool
    let fallbackText: String
    let onRecordTapped: () -> Void
    let onFallbackTextChanged: (String) -> Void
    let onFallbackSubmit: () -> Void

    var body: some View {
        VStack(spacing: AppSpacing.md) {
            if permissionDenied {
                permissionDeniedView
            } else {
                recordingArea
            }
        }
        .padding(.horizontal, AppSpacing.screenPadding)
    }

    // MARK: - Subviews

    @ViewBuilder
    private var recordingArea: some View {
        // Record / stop button
        Button(action: onRecordTapped) {
            ZStack {
                Circle()
                    .fill(isRecording ? AppColor.gradeIncorrect : AppColor.primary)
                    .frame(width: 80, height: 80)
                    .scaleEffect(isRecording ? 1.1 : 1.0)
                    .animation(.easeInOut(duration: 0.6).repeatForever(autoreverses: true), value: isRecording)

                Image(systemName: isRecording ? "stop.fill" : "mic.fill")
                    .font(.system(size: 32))
                    .foregroundStyle(.white)
            }
        }
        .buttonStyle(.plain)
        .disabled(isEvaluating)

        // Status text
        if isEvaluating {
            HStack(spacing: AppSpacing.sm) {
                ProgressView()
                    .controlSize(.small)
                Text("Evaluating…")
                    .font(AppFont.caption)
                    .foregroundStyle(AppColor.textSecondary)
            }
        } else if isRecording {
            Text("Listening…")
                .font(AppFont.caption)
                .foregroundStyle(AppColor.textSecondary)
        } else {
            Text("Tap to speak")
                .font(AppFont.caption)
                .foregroundStyle(AppColor.textTertiary)
        }

        // Live transcription preview
        if let recognizedText, !recognizedText.isEmpty {
            Text("Heard: \"\(recognizedText)\"")
                .font(AppFont.body)
                .foregroundStyle(AppColor.textSecondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, AppSpacing.xl)
        }
    }

    @ViewBuilder
    private var permissionDeniedView: some View {
        VStack(spacing: AppSpacing.md) {
            Image(systemName: "mic.slash")
                .font(.system(size: 40))
                .foregroundStyle(AppColor.textTertiary)

            Text("Microphone access is required for speak mode.")
                .font(AppFont.body)
                .foregroundStyle(AppColor.textSecondary)
                .multilineTextAlignment(.center)

            #if canImport(UIKit)
            Button {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            } label: {
                HStack(spacing: AppSpacing.xs) {
                    Image(systemName: "gear")
                    Text("Open Settings")
                }
                .font(AppFont.bodyBold)
                .foregroundStyle(AppColor.primary)
            }
            #else
            Text("Open Settings to grant microphone and speech recognition access.")
                .font(AppFont.caption)
                .foregroundStyle(AppColor.textTertiary)
                .multilineTextAlignment(.center)
            #endif

            AppTextField(
                "Type Instead",
                text: Binding(
                    get: { fallbackText },
                    set: { newValue in
                        onFallbackTextChanged(newValue)
                    }
                ),
                placeholder: "Type the word you would have said",
                icon: "keyboard"
            )

            RaisedButton(
                "Submit Typed Answer",
                icon: "arrow.up.circle.fill",
                variant: .secondary,
                size: .large
            ) {
                onFallbackSubmit()
            }
        }
        .padding(AppSpacing.xl)
    }
}
