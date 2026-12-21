import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// The session's « EN COURS » / « EN PAUSE » chip, and « Annuler » beside it
/// (#916). A start tapped by mistake is undone by the button for the first
/// seconds, then it leaves.
struct SessionStatusRow: View {
    var session: SessionRecord
    var paused: Bool
    var cancel: () async -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let isOffered = ActiveSessionStore.canCancel(session)
        HStack {
            Chip(
                label: paused ? "En pause" : "En cours",
                systemIcon: paused ? FouleeIcon.pause : nil,
                tint: paused ? ReadablePalette.orangeText : ReadablePalette.greenText,
                fill: (paused ? FouleeColor.warning : FouleeColor.success).opacity(0.16)
            )
            .textCase(.uppercase)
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
