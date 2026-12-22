import AppIntents
import FouleeDesignSystem
import FouleeLiveActivityModel
import SwiftUI

/// « Pause » or « Reprendre » on the Lock Screen and in the expanded Dynamic
/// Island (#1317): a pause at a red light without unlocking. The intent runs
/// in the app, which holds the outing. No « Arrêter » here: stopping stays in
/// the app, behind its hold-to-stop gesture.
///
/// Drawn like the outing's own Pause button (#1421): a Soleil disc, the glyph
/// in Encre, two bars for « Pause », a triangle for « Reprendre », the same
/// colour for both so the glyph and the word tell them apart.
struct OutingPauseButton: View {
    let isPaused: Bool

    var body: some View {
        if isPaused {
            Button(intent: ResumeOutingIntent()) { disc(String(localized: "Reprendre"), icon: FouleeIcon.play) }
                .buttonStyle(.plain)
        } else {
            Button(intent: PauseOutingIntent()) { disc(String(localized: "Pause"), icon: FouleeIcon.pause) }
                .buttonStyle(.plain)
        }
    }

    private func disc(_ title: String, icon: String) -> some View {
        Label(title, systemImage: icon)
            .labelStyle(.iconOnly)
            .font(.system(.title3, weight: .bold))
            .foregroundStyle(FouleeColor.onAction)
            .frame(width: 48, height: 48)
            .background(FouleeColor.pausing, in: Circle())
            .contentShape(Circle())
    }
}
