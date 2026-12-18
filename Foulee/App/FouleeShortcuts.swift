import AppIntents
import FouleeIntents
import FouleeLiveActivityModel

// periphery:ignore - discovered by the AppIntents runtime at install, never referenced from code.
/// Exposes "J'ai bu un verre", « Commencer une séance », « Où j'en suis
/// aujourd'hui » and the outing's pause and resume (#1317) to Raccourcis,
/// Spotlight, Siri and the Action button — the system registers these phrases
/// automatically at install.
struct FouleeShortcuts: AppShortcutsProvider {
    // periphery:ignore - read by the AppIntents runtime, never from code.
    /// The brand violet, so the tiles in Raccourcis read as Foulée's.
    static var shortcutTileColor: ShortcutTileColor { .purple }

    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: LogWaterIntent(),
            phrases: [
                "J'ai bu un verre dans \(.applicationName)",
                "Ajoute un verre d'eau dans \(.applicationName)"
            ],
            shortTitle: "J'ai bu un verre",
            systemImageName: "drop.fill"
        )
        AppShortcut(
            intent: StartOutingIntent(),
            phrases: [
                "Commence une séance avec \(.applicationName)",
                "Commence une sortie avec \(.applicationName)",
                "Commence une \(\.$activity) avec \(.applicationName)",
                "Démarre une \(\.$activity) avec \(.applicationName)"
            ],
            shortTitle: "Commencer une séance",
            systemImageName: "figure.walk"
        )
        AppShortcut(
            intent: TodayStatusIntent(),
            phrases: [
                "Où j'en suis dans \(.applicationName)",
                "Où j'en suis aujourd'hui avec \(.applicationName)",
                "Mes jours d'affilée dans \(.applicationName)"
            ],
            shortTitle: "Où j'en suis aujourd'hui",
            systemImageName: "flame.fill"
        )
        // A pause at a red light without unlocking (#1317); stopping stays
        // in the app, behind its hold-to-stop gesture.
        AppShortcut(
            intent: PauseOutingIntent(),
            phrases: [
                "Mets ma sortie en pause dans \(.applicationName)",
                "Mets ma séance en pause dans \(.applicationName)",
                "Pause dans \(.applicationName)"
            ],
            shortTitle: "Mettre en pause",
            systemImageName: "pause.fill"
        )
        AppShortcut(
            intent: ResumeOutingIntent(),
            phrases: [
                "Reprends ma sortie dans \(.applicationName)",
                "Reprends ma séance dans \(.applicationName)"
            ],
            shortTitle: "Reprendre",
            systemImageName: "play.fill"
        )
    }
}
