import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// The one action of each strength phase, pinned at the bottom of the page
/// (#1033, ADR 0008): it used to come after the clock, the tiles and the set
/// rows, below the fold of a 40 mm. « Série terminée » during a set, « Repos »
/// once a free set is done, « Commencer la série » during a rest or the wait.
///
/// Paused, it is « Reprendre » (#1330): the pause used to take the button
/// away mid-set, and the way back was two pages over.
struct WatchStrengthPrimaryAction: View {
    let status: StrengthStatus
    var isPaused = false
    var onStart: () -> Void
    var onFinishSet: () -> Void
    var onRest: () -> Void
    var onResume: () -> Void = {}

    var body: some View {
        // A double tap of the fingers runs it (#1326): hands on the bar.
        Group {
            if isPaused {
                WatchStrengthResumeButton(resume: onResume)
            } else {
                phaseAction
            }
        }
        .handGestureShortcut(.primaryAction)
    }

    @ViewBuilder private var phaseAction: some View {
        switch status.primaryAction {
        case .rest:
            Button(action: onRest) {
                Label(String(localized: "Repos \(status.rest.label())"), systemImage: FouleeIcon.timer)
            }
            .tint(SessionActivity.strength.tint)
            .accessibilityHint(Text("Lance le repos avant la série suivante"))
        case .finishSet:
            Button("Série terminée", systemImage: FouleeIcon.check, action: onFinishSet)
                .tint(SessionActivity.strength.tint)
        case .startSet:
            Button("Commencer la série", systemImage: FouleeIcon.play, action: onStart)
                .tint(SessionActivity.strength.tint)
                .accessibilityHint(status.isBetweenSets ? Text("Lance la série suivante") : Text("Lance la série quand tu es en place"))
        }
    }
}

/// « Reprendre », in the paused session's colour. Named so a test can tap it.
struct WatchStrengthResumeButton: View {
    var resume: () -> Void

    var body: some View {
        Button("Reprendre", systemImage: FouleeIcon.play, action: resume)
            .tint(FouleeColor.resume)
    }
}
