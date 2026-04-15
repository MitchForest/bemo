import ComposableArchitecture
import Core
import SharedUI
import SwiftUI

struct SettingsView: View {
    @Bindable var store: StoreOf<SettingsFeature>

    @State private var goalSlider: Double = 15

    var body: some View {
        Group {
            if store.isLoading {
                ProgressView()
            } else {
                settingsForm
            }
        }
        .navigationTitle("Settings")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .onAppear {
            store.send(.onAppear)
        }
        .onChange(of: store.preferences.dailyXPGoal) { _, newValue in
            goalSlider = Double(newValue)
        }
    }

    private var settingsForm: some View {
        ScrollView {
            VStack(spacing: AppSpacing.xl) {
                if let errorMessage = store.errorMessage {
                    ContentCard {
                        HStack(alignment: .top, spacing: AppSpacing.sm) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(AppColor.accent)
                            Text(errorMessage)
                                .font(AppFont.body)
                                .foregroundStyle(AppColor.textSecondary)
                            Spacer()
                        }
                    }
                }

                // Study Goals
                ContentCard {
                    VStack(alignment: .leading, spacing: AppSpacing.lg) {
                        Text("Study Goals")
                            .font(AppFont.headline)
                            .foregroundStyle(AppColor.textPrimary)

                        VStack(spacing: AppSpacing.sm) {
                            AppSlider(
                                "Daily XP Goal",
                                value: $goalSlider,
                                range: 5...100,
                                step: 5,
                                valueLabel: "\(Int(goalSlider)) XP",
                                tint: AppColor.accent
                            )
                            .onChange(of: goalSlider) { _, newValue in
                                store.send(.dailyGoalChanged(Int(newValue)))
                            }

                            Text(estimatedTime)
                                .font(AppFont.caption)
                                .foregroundStyle(AppColor.textTertiary)
                        }

                        sessionLengthPicker
                    }
                }

                // Difficulty
                ContentCard {
                    VStack(alignment: .leading, spacing: AppSpacing.md) {
                        Text("Difficulty")
                            .font(AppFont.headline)
                            .foregroundStyle(AppColor.textPrimary)

                        Picker("Starting Level", selection: startingDifficultyBinding) {
                            Text("Level 1 — Recognition").tag(1)
                            Text("Level 2 — Cued Recall").tag(2)
                        }
                        .pickerStyle(.segmented)

                        Text("New cards start at this difficulty level.")
                            .font(AppFont.caption)
                            .foregroundStyle(AppColor.textTertiary)
                    }
                }

                // Input Preferences
                ContentCard {
                    VStack(alignment: .leading, spacing: AppSpacing.md) {
                        Text("Input")
                            .font(AppFont.headline)
                            .foregroundStyle(AppColor.textPrimary)

                        Toggle("Autoplay Audio", isOn: autoplayBinding)
                            .font(AppFont.body)
                            .tint(AppColor.primary)

                        Toggle("Prefer Handwriting", isOn: preferHandwritingBinding)
                            .font(AppFont.body)
                            .tint(AppColor.primary)

                        Text("When available, default to handwriting over typing.")
                            .font(AppFont.caption)
                            .foregroundStyle(AppColor.textTertiary)
                    }
                }

                // Feedback
                ContentCard {
                    VStack(alignment: .leading, spacing: AppSpacing.md) {
                        Text("Feedback")
                            .font(AppFont.headline)
                            .foregroundStyle(AppColor.textPrimary)

                        Toggle("Haptic Feedback", isOn: hapticsBinding)
                            .font(AppFont.body)
                            .tint(AppColor.primary)

                        Toggle("Sound Effects", isOn: soundBinding)
                            .font(AppFont.body)
                            .tint(AppColor.primary)
                    }
                }

                // About
                ContentCard {
                    VStack(alignment: .leading, spacing: AppSpacing.sm) {
                        Text("About")
                            .font(AppFont.headline)
                            .foregroundStyle(AppColor.textPrimary)

                        HStack {
                            Text("Version")
                                .font(AppFont.body)
                                .foregroundStyle(AppColor.textSecondary)
                            Spacer()
                            Text(appVersion)
                                .font(AppFont.body)
                                .foregroundStyle(AppColor.textTertiary)
                        }

                        Text("Built with Swift, TCA, and FSRS")
                            .font(AppFont.caption)
                            .foregroundStyle(AppColor.textTertiary)
                    }
                }
            }
            .padding(.horizontal, AppSpacing.screenPadding)
            .padding(.top, AppSpacing.sm)
            .padding(.bottom, AppSpacing.xxl)
        }
    }

    // MARK: - Session Length Picker

    private var sessionLengthPicker: some View {
        VStack(alignment: .leading, spacing: AppSpacing.xs) {
            Text("Session Length")
                .font(AppFont.body)
                .foregroundStyle(AppColor.textSecondary)

            HStack(spacing: AppSpacing.sm) {
                ForEach([10, 15, 20, 25], id: \.self) { count in
                    Button {
                        store.send(.sessionLengthChanged(count))
                    } label: {
                        Text("\(count)")
                            .font(AppFont.bodyBold)
                            .foregroundStyle(
                                store.preferences.sessionCardLimit == count
                                    ? AppColor.textInverse
                                    : AppColor.textSecondary
                            )
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, AppSpacing.sm)
                            .background(
                                store.preferences.sessionCardLimit == count
                                    ? AppColor.primary
                                    : AppColor.surface
                            )
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                    }
                }
            }

            Text("cards per session")
                .font(AppFont.caption)
                .foregroundStyle(AppColor.textTertiary)
        }
    }

    // MARK: - Bindings

    private var startingDifficultyBinding: Binding<Int> {
        Binding(
            get: { store.preferences.startingDifficultyLevel },
            set: { store.send(.startingDifficultyChanged($0)) }
        )
    }

    private var autoplayBinding: Binding<Bool> {
        Binding(
            get: { store.preferences.autoplayAudio },
            set: { store.send(.autoplayAudioToggled($0)) }
        )
    }

    private var preferHandwritingBinding: Binding<Bool> {
        Binding(
            get: { store.preferences.preferHandwriting },
            set: { store.send(.preferHandwritingToggled($0)) }
        )
    }

    private var hapticsBinding: Binding<Bool> {
        Binding(
            get: { store.preferences.hapticsEnabled },
            set: { store.send(.hapticsToggled($0)) }
        )
    }

    private var soundBinding: Binding<Bool> {
        Binding(
            get: { store.preferences.soundEffectsEnabled },
            set: { store.send(.soundEffectsToggled($0)) }
        )
    }

    // MARK: - Computed

    private var estimatedTime: String {
        let minutes = max(5, Int(Double(store.preferences.dailyXPGoal) / 1.5))
        let rounded = (minutes / 5) * 5
        return "~\(max(5, rounded)) minutes of study"
    }

    private var appVersion: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.1"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }
}
