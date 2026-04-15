// ShimmerEffect — Loading placeholder with an animated gradient sweep.
// Use while content is loading or AI is generating.

import SwiftUI

// MARK: - Shimmer Modifier

/// Overlays an animated gradient sweep on the view for loading states.
///
/// The gradient band slides from left to right in a loop,
/// creating the "shimmer" loading effect.
///
/// ```swift
/// RoundedRectangle(cornerRadius: 12)
///     .fill(AppColor.surfaceRecessed)
///     .frame(height: 20)
///     .shimmer(isActive: isLoading)
/// ```
struct ShimmerModifier: ViewModifier {
    let isActive: Bool

    @State private var phase: CGFloat = -1

    func body(content: Content) -> some View {
        content
            .overlay {
                if isActive {
                    GeometryReader { geo in
                        LinearGradient(
                            colors: [
                                .clear,
                                .white.opacity(0.3),
                                .clear
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                        .frame(width: geo.size.width * 0.6)
                        .offset(x: geo.size.width * phase)
                        .onAppear {
                            withAnimation(
                                .linear(duration: 1.2)
                                    .repeatForever(autoreverses: false)
                            ) {
                                phase = 1.5
                            }
                        }
                    }
                    .clipped()
                }
            }
    }
}

extension View {
    /// Applies a shimmer loading animation.
    public func shimmer(isActive: Bool = true) -> some View {
        modifier(ShimmerModifier(isActive: isActive))
    }
}

// MARK: - Skeleton Placeholder

/// A rounded placeholder shape for skeleton loading screens.
///
/// ```swift
/// VStack(spacing: 8) {
///     SkeletonBlock(height: 20, width: 200)
///     SkeletonBlock(height: 14)
///     SkeletonBlock(height: 14, width: 160)
/// }
/// ```
struct SkeletonBlock: View {
    private let height: CGFloat
    private let width: CGFloat?
    private let radius: CGFloat

    init(height: CGFloat = 16, width: CGFloat? = nil, radius: CGFloat = AppRadius.xs) {
        self.height = height
        self.width = width
        self.radius = radius
    }

    var body: some View {
        RoundedRectangle(cornerRadius: radius)
            .fill(AppColor.surfaceRecessed)
            .frame(width: width, height: height)
            .frame(maxWidth: width == nil ? .infinity : nil, alignment: .leading)
            .shimmer()
    }
}

// MARK: - Previews

#Preview("Shimmer") {
    VStack(spacing: 16) {
        ContentCard {
            VStack(alignment: .leading, spacing: 10) {
                SkeletonBlock(height: 22, width: 180)
                SkeletonBlock(height: 14)
                SkeletonBlock(height: 14, width: 220)
            }
        }

        ContentCard {
            HStack(spacing: 12) {
                Circle()
                    .fill(AppColor.surfaceRecessed)
                    .frame(width: 44, height: 44)
                    .shimmer()

                VStack(alignment: .leading, spacing: 6) {
                    SkeletonBlock(height: 16, width: 140)
                    SkeletonBlock(height: 12, width: 200)
                }
            }
        }
    }
    .padding(AppSpacing.screenPadding)
    .background(AppColor.background)
}
