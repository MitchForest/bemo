#if canImport(PencilKit) && canImport(UIKit)
import PencilKit
import SwiftUI

/// A SwiftUI view wrapping `PKCanvasView` for Apple Pencil handwriting input.
///
/// The component exposes a `PKDrawing` binding so the parent can read/clear the
/// canvas state. Clear the canvas by setting `drawing = PKDrawing()`.
public struct HandwritingCanvas: UIViewRepresentable {
    @Binding public var drawing: PKDrawing
    public var isEnabled: Bool
    public var strokeColor: UIColor
    public var strokeWidth: CGFloat

    public init(
        drawing: Binding<PKDrawing>,
        isEnabled: Bool = true,
        strokeColor: UIColor = .label,
        strokeWidth: CGFloat = 3.0
    ) {
        self._drawing = drawing
        self.isEnabled = isEnabled
        self.strokeColor = strokeColor
        self.strokeWidth = strokeWidth
    }

    public func makeUIView(context: Context) -> PKCanvasView {
        let canvas = PKCanvasView()
        canvas.delegate = context.coordinator
        canvas.backgroundColor = .clear
        canvas.isOpaque = false
        canvas.tool = PKInkingTool(.pen, color: strokeColor, width: strokeWidth)

        #if targetEnvironment(simulator)
        canvas.drawingPolicy = .anyInput
        #else
        canvas.drawingPolicy = .pencilOnly
        #endif

        return canvas
    }

    public func updateUIView(_ canvas: PKCanvasView, context: Context) {
        // Only update drawing if it changed externally (e.g., parent cleared it).
        if canvas.drawing != drawing {
            canvas.drawing = drawing
        }
        canvas.isUserInteractionEnabled = isEnabled
        canvas.tool = PKInkingTool(.pen, color: strokeColor, width: strokeWidth)
    }

    public func makeCoordinator() -> Coordinator {
        Coordinator(drawing: $drawing)
    }

    public final class Coordinator: NSObject, PKCanvasViewDelegate {
        @Binding var drawing: PKDrawing

        init(drawing: Binding<PKDrawing>) {
            self._drawing = drawing
        }

        public func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) {
            drawing = canvasView.drawing
        }
    }

    // MARK: - Image Export

    /// Renders a `PKDrawing` to PNG image data.
    ///
    /// Returns `nil` if the drawing is empty (no strokes).
    /// Pads the drawing bounds by 8pt on each side to avoid clipping edge strokes.
    /// The caller must provide a context-derived display scale.
    public static func exportImage(
        from drawing: PKDrawing,
        scale: CGFloat
    ) -> Data? {
        guard !drawing.bounds.isEmpty else { return nil }

        let padding: CGFloat = 8.0
        let bounds = drawing.bounds.insetBy(dx: -padding, dy: -padding)
        let image = drawing.image(from: bounds, scale: scale)
        return image.pngData()
    }
}
#endif
