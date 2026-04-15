import ComposableArchitecture
import Persistence
import SharedUI
import SwiftUI

struct StatsView: View {
    let store: StoreOf<StatsFeature>

    var body: some View {
        Group {
            if store.isLoading {
                ProgressView()
            } else if let loadError = store.loadError {
                EmptyState(
                    icon: "exclamationmark.triangle",
                    title: "Couldn't Load Stats",
                    subtitle: loadError,
                    actionTitle: "Try Again"
                ) {
                    store.send(.onAppear)
                }
            } else if let stats = store.stats {
                statsContent(stats)
            }
        }
        .navigationTitle("Stats")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .onAppear { store.send(.onAppear) }
    }

    private func statsContent(_ stats: DeckStatsSnapshot) -> some View {
        let displayedHistory = Array(stats.reviewHistory.suffix(14))

        return ScrollView {
            VStack(spacing: AppSpacing.lg) {
                // Due counts
                HStack(spacing: AppSpacing.md) {
                    StatCard(
                        icon: "clock",
                        iconColor: AppColor.accent,
                        label: "Due Today",
                        value: "\(stats.dueToday)"
                    )
                    StatCard(
                        icon: "calendar",
                        iconColor: AppColor.secondary,
                        label: "Due This Week",
                        value: "\(stats.dueThisWeek)"
                    )
                }

                // Retention rate
                StatCard(
                    icon: "chart.line.uptrend.xyaxis",
                    iconColor: AppColor.primary,
                    label: "Retention (30d)",
                    value: "\(Int(stats.retentionRate * 100))%"
                )

                // Accuracy by template
                if !stats.templateAccuracy.isEmpty {
                    ContentCard {
                        VStack(alignment: .leading, spacing: AppSpacing.md) {
                            Text("Accuracy by Template")
                                .font(AppFont.headline)
                                .foregroundStyle(AppColor.textPrimary)

                            ForEach(stats.templateAccuracy) { template in
                                VStack(alignment: .leading, spacing: AppSpacing.xxs) {
                                    HStack {
                                        Text(template.templateName)
                                            .font(AppFont.body)
                                            .foregroundStyle(AppColor.textSecondary)
                                        Spacer()
                                        Text("\(Int(template.rate * 100))%")
                                            .font(AppFont.bodyBold)
                                            .foregroundStyle(AppColor.textPrimary)
                                    }
                                    ProgressBar(
                                        value: template.rate,
                                        total: 1.0,
                                        style: template.rate >= 0.8 ? .primary : .accent,
                                        height: 6
                                    )
                                }
                            }
                        }
                    }
                }

                // Review history
                if !displayedHistory.isEmpty {
                    ContentCard {
                        VStack(alignment: .leading, spacing: AppSpacing.md) {
                            Text("Recent Reviews")
                                .font(AppFont.headline)
                                .foregroundStyle(AppColor.textPrimary)

                            ForEach(displayedHistory) { day in
                                HStack {
                                    Text(formatDate(day.dateString))
                                        .font(AppFont.caption)
                                        .foregroundStyle(AppColor.textSecondary)
                                        .frame(width: 80, alignment: .leading)

                                    reviewBar(count: day.count, max: maxReviewCount(displayedHistory))

                                    Text("\(day.count)")
                                        .font(AppFont.caption)
                                        .foregroundStyle(AppColor.textTertiary)
                                        .frame(width: 30, alignment: .trailing)
                                }
                            }
                        }
                    }
                }

                // No data state
                let hasNoReviews = stats.reviewHistory.allSatisfy { $0.count < 1 }
                if stats.templateAccuracy.isEmpty && hasNoReviews {
                    EmptyState(
                        icon: "chart.bar",
                        title: "No data yet",
                        subtitle: "Complete some reviews to see your stats."
                    )
                }
            }
            .padding(.horizontal, AppSpacing.screenPadding)
            .padding(.top, AppSpacing.sm)
        }
    }

    private func reviewBar(count: Int, max: Int) -> some View {
        GeometryReader { geo in
            let fraction = max > 0 ? CGFloat(count) / CGFloat(max) : 0
            RoundedRectangle(cornerRadius: 3)
                .fill(AppColor.primary.opacity(0.6))
                .frame(width: geo.size.width * fraction, height: 8)
                .frame(maxHeight: .infinity, alignment: .center)
        }
        .frame(height: 12)
    }

    private func maxReviewCount(_ history: [DayReviewCount]) -> Int {
        history.map(\.count).max() ?? 1
    }

    private func formatDate(_ dateString: String) -> String {
        let input = DateFormatter()
        input.dateFormat = "yyyy-MM-dd"
        guard let date = input.date(from: dateString) else { return dateString }
        let output = DateFormatter()
        output.dateFormat = "MMM d"
        return output.string(from: date)
    }
}
