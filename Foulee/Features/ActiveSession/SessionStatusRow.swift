import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// The session's « EN COURS » / « EN PAUSE » chip, and « Annuler » beside it
/// (#916). A sport picked by mistake starts at once, as on the watch: the
/// button undoes it for the first seconds, then leaves.
struct SessionStatusRow: View {
    var session: SessionRecord
    var paused: Bool
    var cancel: () async -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let isOffered = ActiveSessionStore.canCancel(session)
        HStack {
            Chip(
                label: paused ? "EN PAUSE" : "EN COURS",
                systemIcon: paused ? FouleeIcon.pause : nil,
                tint: paused ? ReadablePalette.orangeText : ReadablePalette.greenText,
                fill: (paused ? FouleeColor.warning : FouleeColor.success).opacity(0.16)
            )
            Spacer()
            if isOffered {
                Button("Annuler") { Task { await cancel() } }
                    .font(FouleeFont.callout.weight(.semibold))
                    .foregroundStyle(ReadablePalette.purpleText)
                    .frame(minHeight: 44)
                    .accessibilityHint("Arrête la séance sans l'enregistrer")
                    .transition(.opacity)
            }
        }
        .animation(reduceMotion ? nil : .default, value: isOffered)
    }
}
