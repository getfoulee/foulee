import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// The top card's main button, kept within reach once the card has scrolled
/// away (#1210): Démarrer is what the app is opened for, as the watch keeps
/// its main action pinned (ADR 0008, D1). « Marche sur ma Watch » brings a
/// small iPhone button beside it.
struct StartCapsule: View {
    var sport: SessionActivity
    var canStartOnWatch: Bool
    var watchStart: WatchStart
    var onStartOnWatch: () -> Void
    var onStart: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            if canStartOnWatch {
                StartOnWatchButton(sport: sport, state: watchStart, action: onStartOnWatch)
                RoundActionButton(label: "Sur l'iPhone", systemImage: FouleeIcon.phone, size: .regular, action: onStart)
            } else {
                PrimaryButton(title: sport.startTitle, systemIcon: FouleeIcon.play, action: onStart)
            }
        }
        .padding(8)
        .fouleeGlass(cornerRadius: 34)
        .screenColumn()
        .padding(.bottom, 8)
    }
}

extension SessionActivity {
    /// « Démarrer · Marche », the home's main button: a no-break space before
    /// the dot, so a second line never starts with « · Marche » (#1459).
    var startTitle: LocalizedStringResource {
        "Démarrer\u{00A0}· \(label)"
    }
}
