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
            if state == .starting {
                starting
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

    /// Same pill, same height, so nothing moves while the watch wakes.
    private var starting: some View {
        HStack(spacing: 8) {
            ProgressView()
                .tint(FouleeColor.onAction)
            Text("Démarrage sur ta montre…")
        }
        .font(FouleeFont.headline)
        .foregroundStyle(FouleeColor.onAction)
        .frame(maxWidth: .infinity, minHeight: 50)
        .background(FouleeColor.buttonGradient, in: Capsule())
        .accessibilityElement(children: .combine)
    }
}
