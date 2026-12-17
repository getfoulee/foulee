import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// The transition screen of a triathlon (#754): which transition, how long it
/// has lasted, and one button to the next discipline — the only thing a
/// wearer changing shoes needs.
///
/// Its clock is the transition's own: the race's is above it, on the page.
struct WatchTriathlonTransition: View {
    let progress: TriathlonProgress
    var onNext: () -> Void

    var body: some View {
        VStack(spacing: 6) {
            Text(progress.stage.label)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
            Text(timerInterval: progress.since...progress.since.addingTimeInterval(WatchWorkoutMetrics.clockSpan), countsDown: false)
                .scaledNumericFont(size: 26, weight: .semibold)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .accessibilityLabel(Text(progress.stage.label))
                .accessibilityValue(spokenDurationText(seconds: Date.now.timeIntervalSince(progress.since)))
            if let next = progress.stage.next, let activity = next.activity {
                Button(action: onNext) {
                    Label(next.label, systemImage: activity.icon)
                }
                .tint(activity.tint)
                .handGestureShortcut(.primaryAction)
            }
        }
    }
}
