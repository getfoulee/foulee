import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// The one action of each strength phase, pinned at the bottom of the page
/// (#1033, ADR 0008): it used to come after the clock, the tiles and the set
/// rows, below the fold of a 40 mm. « Série terminée » during a set, « Repos »
/// once a free set is done, « Commencer la série » during a rest or the wait.
struct WatchStrengthPrimaryAction: View {
    let status: StrengthStatus
    var isPaused = false
    var onStart: () -> Void
    var onFinishSet: () -> Void
    var onRest: () -> Void

    var body: some View {
        switch status.primaryAction {
        case .rest:
            Button(action: onRest) {
                Label(String(localized: "Repos \(status.rest.label())"), systemImage: FouleeIcon.timer)
            }
            .tint(SessionActivity.strength.tint)
            .accessibilityHint(Text("Lance le repos avant la série suivante"))
        case .finishSet:
            if !isPaused {
                Button("Série terminée", systemImage: FouleeIcon.check, action: onFinishSet)
                    .tint(SessionActivity.strength.tint)
            }
        case .startSet:
            Button("Commencer la série", systemImage: FouleeIcon.play, action: onStart)
                .tint(SessionActivity.strength.tint)
                .disabled(isPaused)
                .accessibilityHint(status.isBetweenSets ? Text("Lance la série suivante") : Text("Lance la série quand tu es en place"))
        }
    }
}
