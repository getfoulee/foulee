import AppIntents
import FouleeDesignSystem
import SwiftUI
import WidgetKit

/// « J'ai bu » in the watch's Control Center and Smart Stack (#1327): logs
/// the glass from the widget process, without opening the app, and answers
/// « Verre noté : +250 ml » as Siri does.
struct WatchLogWaterControl: ControlWidget {
    static let kind = "com.eno33.foulee.watchLogWaterControl"

    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: Self.kind) {
            ControlWidgetButton(action: LogWaterIntent()) {
                Label("J'ai bu", systemImage: FouleeIcon.water)
            }
        }
        .displayName("J'ai bu")
        .description("Enregistre un verre d'eau dans Santé.")
    }
}

/// « Démarrer » in the watch's Control Center and Smart Stack (#1327): opens
/// Foulée and starts what the home's « Démarrer » would, the last sport (#743).
struct WatchStartControl: ControlWidget {
    static let kind = "com.eno33.foulee.watchStartControl"

    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: Self.kind) {
            ControlWidgetButton(action: StartOutingIntent()) {
                Label("Démarrer", systemImage: FouleeIcon.play)
            }
        }
        .displayName("Démarrer")
        .description("Démarre ton dernier sport en un appui.")
    }
}
