import FouleeDesignSystem
import AppIntents
import FouleeDomain
import FouleeIntents
import SwiftUI
import WidgetKit

/// « Commencer une sortie » in Control Center, on the Lock Screen and on the
/// iPhone's Action button (issue #606). The sport is picked when the control
/// is added; left empty, the last sport starts, as on the home button (#743).
struct StartOutingControl: ControlWidget {
    static let kind = "com.eno33.foulee.startOutingControl"

    var body: some ControlWidgetConfiguration {
        AppIntentControlConfiguration(kind: Self.kind, intent: StartOutingControlConfiguration.self) { configuration in
            ControlWidgetButton(action: StartOutingIntent(activity: configuration.activity)) {
                Label(configuration.activity?.controlTitle ?? "Commencer une séance",
                      systemImage: configuration.activity?.symbolName ?? ActivityGlyph.walk)
            }
        }
        .displayName("Commencer une séance")
        .description("Ouvre Foulée et démarre une séance.")
    }
}

struct StartOutingControlConfiguration: ControlConfigurationIntent {
    static var title: LocalizedStringResource { "Commencer une séance" }

    @Parameter(title: "Sport")
    var activity: OutingActivity?
}

/// « J'ai bu un verre » in Control Center and on the Action button: logs the
/// glass from the widget process, like the hydration widget's button, without
/// opening the app.
struct LogWaterControl: ControlWidget {
    static let kind = "com.eno33.foulee.logWaterControl"

    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: Self.kind) {
            ControlWidgetButton(action: LogWaterIntent()) {
                Label("J'ai bu un verre", systemImage: FouleeIcon.water)
            }
        }
        .displayName("J'ai bu un verre")
        .description("Enregistre un verre d'eau dans Santé.")
    }
}

private extension OutingActivity {
    var controlTitle: LocalizedStringKey {
        switch self {
        case .walking: "Commencer une marche"
        case .running: "Commencer une course"
        case .automatic: "Commencer une séance"
        case .hiking: "Commencer une randonnée"
        case .trailRunning: "Commencer un trail"
        case .strength: "Commencer une séance de renfo"
        case .hiit: "Commencer une séance de HIIT"
        case .yoga: "Commencer une séance de yoga"
        case .rowing: "Commencer une séance de rameur"
        case .elliptical: "Commencer une séance d'elliptique"
        case .indoorRunning: "Commencer une course sur tapis"
        case .cycling: "Commencer une sortie à vélo"
        }
    }

    /// The sport's own figure (#747); « Dernier sport » keeps the walker.
    var symbolName: String {
        activity?.icon ?? ActivityGlyph.walk
    }
}
