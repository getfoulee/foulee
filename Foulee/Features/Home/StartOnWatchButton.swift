import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// « Marche sur ma Watch », and what became of the tap (#911): the watch
/// takes seconds to wake and answer with a mirror, so the button says it is
/// starting the instant it is touched, and says so plainly when the watch
/// never answers.
struct StartOnWatchButton: View {
    var sport: SessionActivity
    var state: WatchStart
    var action: () -> Void

    var body: some View {
        VStack(spacing: 6) {
            // Same pill while the watch wakes, so nothing moves.
            if state == .starting {
                PrimaryButton(title: "Démarrage sur ta montre…", isLoading: true) {}
            } else {
                PrimaryButton(title: "\(sport.label) sur ta montre", systemIcon: FouleeIcon.watch, action: action)
            }
            if state == .failed {
                Text("Ta montre ne répond pas : rapproche-la de ton iPhone ou ouvre Foulée dessus.")
                    .font(FouleeFont.footnote)
                    .foregroundStyle(ReadablePalette.orangeText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .sensoryFeedback(trigger: state) { _, now in
            switch now {
            case .starting: FouleeHaptic.feedback(for: .start)
            case .failed: FouleeHaptic.error
            case .idle: nil
            }
        }
    }
}
