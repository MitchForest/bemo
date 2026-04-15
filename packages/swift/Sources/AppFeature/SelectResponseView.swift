import Core
import SharedUI
import SwiftUI

/// Multiple-choice response for Select mode: 4 options, tap to select, then submit.
struct SelectResponseView: View {
    let options: [String]
    let selectedOption: String?
    let grade: Grade?
    let isEvaluating: Bool
    let expectedAnswer: String
    let onSelect: (String) -> Void
    let onSubmit: () -> Void

    var body: some View {
        VStack(spacing: AppSpacing.md) {
            ForEach(options, id: \.self) { option in
                optionButton(option)
            }

            RaisedButton(
                "Submit",
                variant: .primary,
                size: .large,
                isLoading: isEvaluating
            ) {
                onSubmit()
            }
            .disabled(selectedOption == nil || isEvaluating)
            .opacity(selectedOption == nil ? 0.5 : 1.0)
        }
        .padding(.horizontal, AppSpacing.screenPadding)
    }

    @ViewBuilder
    private func optionButton(_ option: String) -> some View {
        let isSelected = selectedOption == option
        let hasGrade = grade != nil
        let isCorrectAnswer = option == expectedAnswer

        Button {
            if !hasGrade {
                onSelect(option)
            }
        } label: {
            HStack {
                Text(option)
                    .font(AppFont.body)
                    .foregroundStyle(optionTextColor(option: option))
                Spacer()
                if hasGrade && isCorrectAnswer {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(AppColor.gradeCorrect)
                } else if hasGrade && isSelected && !isCorrectAnswer {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(AppColor.gradeIncorrect)
                }
            }
            .padding(AppSpacing.lg)
            .background(optionBackground(option: option))
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(optionBorder(option: option), lineWidth: isSelected ? 2 : 1)
            )
        }
        .disabled(hasGrade)
    }

    private func optionTextColor(option: String) -> Color {
        guard grade != nil else {
            return option == selectedOption ? AppColor.textPrimary : AppColor.textSecondary
        }
        if option == expectedAnswer { return AppColor.gradeCorrect }
        if option == selectedOption { return AppColor.gradeIncorrect }
        return AppColor.textTertiary
    }

    private func optionBackground(option: String) -> Color {
        guard grade != nil else {
            return option == selectedOption ? AppColor.primaryTint : AppColor.surface
        }
        if option == expectedAnswer { return AppColor.gradeCorrect.opacity(0.1) }
        if option == selectedOption { return AppColor.gradeIncorrect.opacity(0.1) }
        return AppColor.surface
    }

    private func optionBorder(option: String) -> Color {
        guard grade != nil else {
            return option == selectedOption ? AppColor.primary : AppColor.borderSubtle
        }
        if option == expectedAnswer { return AppColor.gradeCorrect }
        if option == selectedOption { return AppColor.gradeIncorrect }
        return AppColor.borderSubtle
    }
}
