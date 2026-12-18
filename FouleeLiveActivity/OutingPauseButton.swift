import AppIntents
import FouleeDesignSystem
import FouleeLiveActivityModel
import SwiftUI

/// « Pause » or « Reprendre » on the Lock Screen and in the expanded Dynamic
/// Island (#1317): a pause at a red light without unlocking. The intent runs
/// in the app, which holds the outing. No « Arrêter » here: stopping stays in
/// the app, behind its hold-to-stop gesture.
struct OutingPauseButton: View {
    let isPaused: Bool

    var body: some View {
        Group {
            if isPaused {
                Button(intent: ResumeOutingIntent()) { label(String(localized: "Reprendre"), icon: FouleeIcon.play) }
            } else {
                Button(intent: PauseOutingIntent()) { label(String(localized: "Mettre en pause"), icon: FouleeIcon.pause) }
            }
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.circle)
        .tint(.accentColor)
    }

    private func label(_ title: String, icon: String) -> some View {
        Label(title, systemImage: icon)
            .labelStyle(.iconOnly)
            .font(.system(.title3, weight: .semibold))
            .frame(width: 28, height: 28)
    }
}
