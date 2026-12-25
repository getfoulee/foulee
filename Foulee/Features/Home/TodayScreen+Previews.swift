import Dependencies
import FouleeDomain
import SwiftUI

// The home's previews, apart from `TodayScreen.swift`, which had reached the
// 500 lines SwiftLint allows.

private struct TodayPreviewWithData: View {
    init() {
        prepareDependencies(previewHealth)
    }
    var body: some View {
        TodayScreen()
            .environment(UserPreferences(defaults: previewDefaults(suite: "preview-today-light")))
            .preferredColorScheme(.light)
    }
}

private struct TodayPreviewLoading: View {
    init() {
        prepareDependencies {
            $0.healthMetrics = HealthMetricsClient(
                requestAuthorization: {
                    try await Task.sleep(for: .seconds(60))
                    return true
                },
                todayMetrics: { .zero },
                dailyMinutes: { _ in [] }
            )
            $0.healthWorkouts = .testValue
            $0.healthWater = .testValue
        }
    }
    var body: some View {
        TodayScreen()
            .environment(UserPreferences(defaults: previewDefaults(suite: "preview-today-loading")))
    }
}

private struct TodayPreviewDark: View {
    init() {
        prepareDependencies(previewHealth)
    }
    var body: some View {
        TodayScreen()
            .environment(UserPreferences(defaults: previewDefaults(suite: "preview-today-dark")))
            .preferredColorScheme(.dark)
    }
}

/// The three Santé clients' preview data: the home reads all of them.
private func previewHealth(_ values: inout DependencyValues) {
    values.healthMetrics = .previewValue
    values.healthWorkouts = .previewValue
    values.healthWater = .previewValue
}

private func previewDefaults(suite: String) -> UserDefaults {
    let defaults = UserDefaults(suiteName: suite) ?? .standard
    defaults.removePersistentDomain(forName: suite)
    return defaults
}

#Preview("With data") { TodayPreviewWithData() }
#Preview("Loading") { TodayPreviewLoading() }
#Preview("Dark") { TodayPreviewDark() }
