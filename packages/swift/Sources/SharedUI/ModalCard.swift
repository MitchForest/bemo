// ModalCard — Full-screen modal overlay with a centered card.
// Used for confirmations, achievements, and detail popups.

import SwiftUI

// MARK: - Modal Card

/// A full-screen overlay presenting a centered card with a dimmed backdrop.
///
/// Animates in with a scale+fade transition. Includes a close button
/// and supports any content via the builder.
///
/// ```swift
/// ModalCard(isPresented: $showModal) {
///     VStack(spacing: 16) {
///         Text("Achievement Unlocked!")
///             .font(AppFont.title)
///         Text("You've completed 7 days in a row!")
///             .font(AppFont.body)
///         RaisedButton("Awesome!", variant: .accent) {
///             showModal = false
///         }
///     }
/// }
/// ```
struct ModalCard<Content: View>: View {
    @Binding private var isPresented: Bool
    private let showClose: Bool
    @ViewBuilder private let content: Content

    @State private var appear = false

    init(
        isPresented: Binding<Bool>,
        showClose: Bool = true,
        @ViewBuilder content: () -> Content
    ) {
        self._isPresented = isPresented
        self.showClose = showClose
        self.content = content()
    }

    var body: some View {
        if isPresented {
            ZStack {
                // Backdrop
                Color.black.opacity(appear ? 0.4 : 0)
                    .ignoresSafeArea()
                    .onTapGesture { dismiss() }

                // Card
                VStack(spacing: 0) {
                    if showClose {
                        HStack {
                            Spacer()
                            IconButton("xmark", variant: .surface, size: .small) {
                                dismiss()
                            }
                        }
                        .padding(.bottom, AppSpacing.sm)
                    }

                    content
                }
                .padding(AppSpacing.xxl)
                .background(AppColor.surfaceElevated, in: RoundedRectangle(cornerRadius: AppRadius.xxl))
                .appBorder(color: AppColor.border, radius: AppRadius.xxl)
                .appShadow(.high)
                .padding(.horizontal, AppSpacing.xxl)
                .scaleEffect(appear ? 1.0 : 0.9)
                .opacity(appear ? 1.0 : 0)
            }
            .onAppear {
                withAnimation(.spring(duration: 0.35, bounce: 0.2)) {
                    appear = true
                }
            }
        }
    }

    private func dismiss() {
        withAnimation(.easeIn(duration: 0.2)) {
            appear = false
        }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(200))
            isPresented = false
        }
    }
}

// MARK: - Modal Modifier

extension View {
    /// Presents a modal card overlay when the binding is true.
    public func modalCard<Content: View>(
        isPresented: Binding<Bool>,
        showClose: Bool = true,
        @ViewBuilder content: @escaping () -> Content
    ) -> some View {
        overlay {
            ModalCard(isPresented: isPresented, showClose: showClose, content: content)
        }
    }
}

// MARK: - Previews

#Preview("Modal Card") {
    ZStack {
        AppColor.background.ignoresSafeArea()

        VStack {
            Text("Background Content")
                .font(AppFont.title)
                .foregroundStyle(AppColor.textPrimary)
        }

        ModalCard(isPresented: .constant(true)) {
            VStack(spacing: AppSpacing.lg) {
                Image(systemName: "trophy.fill")
                    .font(.system(size: 48))
                    .foregroundStyle(AppColor.accent)

                Text("It's Working!")
                    .font(AppFont.title)
                    .foregroundStyle(AppColor.textPrimary)

                Text("You've maintained a 7-day streak. Keep up the great work!")
                    .font(AppFont.body)
                    .foregroundStyle(AppColor.textSecondary)
                    .multilineTextAlignment(.center)

                RaisedButton("Keep the Streak Going", variant: .accent) {}
            }
        }
    }
}
