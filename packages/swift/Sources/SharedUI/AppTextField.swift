// AppTextField — Styled text input with consistent border, focus, and error states.
// Matches the design system's rounded, bordered aesthetic.

import SwiftUI

// MARK: - App Text Field

/// A styled text input with label, border, focus ring, and optional error state.
///
/// Provides consistent text field styling across the app with
/// animated focus transitions and error display.
///
/// ```swift
/// AppTextField(
///     "Word",
///     text: $word,
///     placeholder: "Enter a vocabulary word",
///     icon: "textformat"
/// )
///
/// AppTextField("Answer", text: $answer, error: "Too short")
/// ```
public struct AppTextField: View {
    private let label: String
    private let text: Binding<String>
    private let placeholder: String
    private let icon: String?
    private let error: String?
    private let axis: Axis

    @FocusState private var isFocused: Bool

    public init(
        _ label: String,
        text: Binding<String>,
        placeholder: String = "",
        icon: String? = nil,
        error: String? = nil,
        axis: Axis = .horizontal
    ) {
        self.label = label
        self.text = text
        self.placeholder = placeholder
        self.icon = icon
        self.error = error
        self.axis = axis
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.xs) {
            // Label
            Text(label)
                .font(AppFont.caption)
                .foregroundStyle(AppColor.textSecondary)

            // Input row
            HStack(spacing: AppSpacing.sm) {
                if let icon {
                    Image(systemName: icon)
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(isFocused ? borderColor : AppColor.textTertiary)
                        .frame(width: 20)
                }

                TextField(placeholder, text: text, axis: axis)
                    .font(AppFont.body)
                    .foregroundStyle(AppColor.textPrimary)
                    .focused($isFocused)

                if !text.wrappedValue.isEmpty {
                    Button {
                        text.wrappedValue = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 16))
                            .foregroundStyle(AppColor.textTertiary)
                    }
                }
            }
            .padding(.horizontal, AppSpacing.md)
            .padding(.vertical, AppSpacing.md)
            .background(AppColor.surface, in: RoundedRectangle(cornerRadius: AppRadius.md))
            .overlay {
                RoundedRectangle(cornerRadius: AppRadius.md)
                    .strokeBorder(borderColor, lineWidth: isFocused ? 2 : 1)
            }

            // Error message
            if let error {
                HStack(spacing: AppSpacing.xxs) {
                    Image(systemName: "exclamationmark.circle.fill")
                        .font(.system(size: 11))
                    Text(error)
                        .font(AppFont.caption2)
                }
                .foregroundStyle(AppColor.destructive)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .animation(.easeOut(duration: 0.15), value: isFocused)
        .animation(.easeOut(duration: 0.15), value: error)
    }

    private var borderColor: Color {
        if error != nil { return AppColor.destructive }
        if isFocused { return AppColor.secondary }
        return AppColor.border
    }
}

// MARK: - Previews

#Preview("Text Fields") {
    VStack(spacing: 20) {
        AppTextField(
            "Word",
            text: .constant("enormous"),
            placeholder: "Enter a word",
            icon: "textformat"
        )

        AppTextField(
            "Definition",
            text: .constant(""),
            placeholder: "What does it mean?",
            icon: "book"
        )

        AppTextField(
            "Answer",
            text: .constant("definately"),
            error: "Check your spelling"
        )

        AppTextField(
            "Sentence",
            text: .constant("The cat was enormous."),
            placeholder: "Use the word in a sentence",
            axis: .vertical
        )
    }
    .padding(AppSpacing.screenPadding)
    .background(AppColor.background)
}
