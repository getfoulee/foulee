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
    var hasWalkedToday: Bool
    var onStartOnWatch: () -> Void
    var onStart: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            if canStartOnWatch {
                StartOnWatchButton(sport: sport, state: watchStart, action: onStartOnWatch)
                Button(action: onStart) {
                    Image(systemName: FouleeIcon.play)
                        .font(FouleeFont.headline)
                        .foregroundStyle(.primary)
                        .frame(width: 50, height: 50)
                        .background(.thinMaterial, in: Circle())
                }
                .buttonStyle(.pressable)
                .accessibilityLabel("Sur l'iPhone")
            } else {
                PrimaryButton(
                    title: hasWalkedToday ? "Repartir · \(sport.label)" : "Démarrer · \(sport.label)",
                    systemIcon: sport.icon,
                    action: onStart
                )
            }
        }
        .padding(8)
        .fouleeGlass(cornerRadius: 34)
        .screenColumn()
        .padding(.bottom, 8)
    }
}
