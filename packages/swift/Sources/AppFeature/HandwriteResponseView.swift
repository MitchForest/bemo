#if canImport(PencilKit) && canImport(UIKit)
import Core
import PencilKit
import SharedUI
import SwiftUI

/// The handwrite response area shown during review for `.handwrite` cards.
///
/// The `PKDrawing` lives as `@State` in the view layer — only the exported
/// `Data` crosses into TCA state via `onSubmit`. This keeps `PKDrawing` (which
/// is not `Sendable`) out of the reducer.
struct HandwriteResponseView: View {
    let isEvaluating: Bool
    let canvasHasStrokes: Bool
    let recognizedText: String?
    let onCanvasUpdated: (Bool) -> Void
    let onSubmit: (Data) -> Void

    @Environment(\.displayScale) private var displayScale
    @State private var drawing = PKDrawing()

    var body: some View {
        VStack(spacing: AppSpacing.md) {
            // Canvas
            canvasSection

            // Recognized text caption
            if let recognizedText {
                Text("Read as: '\(recognizedText)'")
                    .font(AppFont.caption)
                    .foregroundStyle(AppColor.textTertiary)
            }

            // Action buttons
            HStack(spacing: AppSpacing.md) {
                GhostButton("Clear", variant: .secondary, size: .medium) {
                    drawing = PKDrawing()
                    onCanvasUpdated(false)
                }
                .disabled(isEvaluating || !canvasHasStrokes)

                RaisedButton("Submit", variant: .primary, size: .medium) {
                    submitCanvas()
                }
                .disabled(!canvasHasStrokes || isEvaluating)
            }
            .padding(.horizontal, AppSpacing.screenPadding)
        }
    }

    @ViewBuilder
    private var canvasSection: some View {
        ZStack {
            HandwritingCanvas(
                drawing: $drawing,
                isEnabled: !isEvaluating
            )
            .frame(height: 200)
            .background(AppColor.surface)
            .clipShape(RoundedRectangle(cornerRadius: AppRadius.md))
            .overlay(
                RoundedRectangle(cornerRadius: AppRadius.md)
                    .stroke(AppColor.border, lineWidth: 1)
            )

            if isEvaluating {
                RoundedRectangle(cornerRadius: AppRadius.md)
                    .fill(.ultraThinMaterial)
                ProgressView()
            }
        }
        .padding(.horizontal, AppSpacing.screenPadding)
        .onChange(of: drawing) {
            onCanvasUpdated(!drawing.bounds.isEmpty)
        }
    }

    private func submitCanvas() {
        guard let imageData = HandwritingCanvas.exportImage(
            from: drawing,
            scale: displayScale
        ) else { return }
        onSubmit(imageData)
    }
}
#endif
