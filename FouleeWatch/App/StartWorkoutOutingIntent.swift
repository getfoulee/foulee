import AppIntents
import FouleeDomain

/// The Action button of the Apple Watch Ultra (issue #607). Its settings list
/// `suggestedWorkouts`: « Dernier sport » first, which starts what
/// « Démarrer » would (#743), then one per sport.
struct StartWorkoutOutingIntent: StartWorkoutIntent {
    static var title: LocalizedStringResource { "Commencer une sortie" }
    // periphery:ignore - read by the AppIntents runtime, never from code.
    /// Hidden from Raccourcis, which already lists `StartOutingIntent`.
    static var isDiscoverable: Bool { false }

    /// What the Action button's settings list.
    static var suggestedWorkouts: [StartWorkoutOutingIntent] {
        WatchOutingActivity.allCases.map { StartWorkoutOutingIntent(style: $0) }
    }

    @Parameter(title: "Sport")
    var workoutStyle: WatchOutingActivity

    // periphery:ignore - read by the AppIntents runtime, never from code.
    var displayRepresentation: DisplayRepresentation {
        WatchOutingActivity.caseDisplayRepresentations[workoutStyle]
            ?? DisplayRepresentation(title: "Sortie")
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        WatchPendingStart.shared.request(StartOutingIntent.activity(for: workoutStyle))
        return .result()
    }
}
