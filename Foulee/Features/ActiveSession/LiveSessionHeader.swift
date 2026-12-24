import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// The live screen's title (#1418, maquettes « Course » and « Vélo »):
/// « Sortie en cours » outdoors, « Séance en cours » in a gym or a pool,
/// « En pause » while paused, « Enregistrement… » once stopped (#1448); and « Annuler » beside it to drop a start tapped by
/// mistake (#916), offered for the first seconds, then gone. A pill that
/// says what it does: « × » closes a screen everywhere else, and keeps what
/// is under it.
struct LiveSessionHeader: View {
    var session: SessionRecord
    var paused: Bool
    var stopping = false
    var cancel: () async -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The title for a session outdoors or not, running or paused: the words
    /// the mirrored screen already says (#1306).
    static func title(isOuting: Bool, paused: Bool, stopping: Bool = false) -> LocalizedStringResource {
        if stopping { return "Enregistrement…" }
        if paused { return "En pause" }
        return isOuting ? "Sortie en cours" : "Séance en cours"
    }

    var body: some View {
        let isOffered = !stopping && ActiveSessionStore.canCancel(session)
        HStack(alignment: .center) {
            Text(Self.title(isOuting: session.activity.sport.descriptor.isOuting, paused: paused, stopping: stopping))
                .font(FouleeFont.title2)
                .foregroundStyle(FouleeColor.ink)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 12)
            if isOffered {
                Button {
                    Task { await cancel() }
                } label: {
                    ActionPillLabel(title: "Annuler", style: .secondary, size: .compact)
                }
                .buttonStyle(.pressable)
                .accessibilityLabel("Annuler la séance")
                .accessibilityHint("Arrête la séance sans l'enregistrer")
                .transition(.opacity)
            }
        }
        // As tall as the button, so the title stays put when it leaves.
        .frame(minHeight: 44)
        .animation(reduceMotion ? nil : .default, value: isOffered)
    }
}
