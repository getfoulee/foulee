import AppIntents
import FouleeDesignSystem
import FouleeHealth
import FouleeDomain
import SwiftUI

/// « Où j'en suis aujourd'hui » for Siri, Raccourcis and Spotlight (issue #605).
/// Answers without opening Foulée, from the same figures as the widgets:
/// the app's snapshot with HealthKit's live reads folded in, or the snapshot
/// alone for a read HealthKit refuses.
struct TodayStatusIntent: AppIntent {
    static var title: LocalizedStringResource { "Où j'en suis aujourd'hui" }
    // periphery:ignore - read by the AppIntents runtime, never from code.
    static var description: IntentDescription {
        IntentDescription(
            "Tes jours d'affilée, tes minutes et tes pas du jour.",
            categoryName: "Activité",
            searchKeywords: ["Jours d'affilée", "Pas", "Objectif"]
        )
    }
    // periphery:ignore - read by the AppIntents runtime, never from code.
    /// Health figures: Siri does not read them to whoever holds a locked phone.
    static var authenticationPolicy: IntentAuthenticationPolicy { .requiresLocalDeviceAuthentication }
    // periphery:ignore - read by the AppIntents runtime, never from code.
    /// The app alone (#1060): it reads Santé with the app's own access.
    @available(iOS 27, *)
    static var allowedExecutionTargets: ExecutionTargets { .main }

    func perform() async throws -> some IntentResult & ProvidesDialog & ShowsSnippetView {
        let snapshot = await WidgetLiveMetrics.freshSnapshot()
        return .result(
            dialog: IntentDialog(LocalizedStringResource(stringLiteral: spokenTodayStatusText(snapshot))),
            view: TodayStatusSnippet(snapshot: snapshot)
        )
    }
}

/// The answer's card: the streak, then the day's two figures, drawn like the
/// home's tiles.
private struct TodayStatusSnippet: View {
    let snapshot: WidgetSnapshot

    var body: some View {
        FigureRow(spacing: 12) {
            MetricTile(
                title: String(localized: "D'affilée"),
                value: "\(snapshot.streak)",
                unit: snapshot.streak == 1 ? String(localized: "jour") : String(localized: "jours"),
                icon: FouleeIcon.flame,
                tint: ReadablePalette.orangeText,
                shape: .card,
                size: .large,
                speech: .spoken(label: spokenStreakText(days: snapshot.streak), value: nil)
            )
            tile(.minutes, snapshot.minutes, goal: snapshot.minutesGoal)
            tile(.steps, snapshot.steps, goal: snapshot.stepsGoal)
        }
        .padding()
    }

    private func tile(_ metric: MetricID, _ value: Int, goal: Int) -> some View {
        MetricTile(
            metric,
            value: value.groupedText(),
            unit: "/ \(goal.groupedText())",
            spokenValue: metric.spokenText(Double(value), goal: Double(goal))
        )
    }
}
