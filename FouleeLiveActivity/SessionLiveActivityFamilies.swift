import FouleeDesignSystem
import FouleeDomain
import FouleeLiveActivityModel
import SwiftUI
import WidgetKit

/// The Live Activity away from the iPhone's Lock Screen (#1058): the
/// watch's Smart Stack and CarPlay ask for the `.small` family, the Lock
/// Screen and the banner for `.medium`.
struct SessionActivityContentView: View {
    let state: SessionActivityState
    let attributes: any SessionActivityContent
    @Environment(\.activityFamily) private var family

    var body: some View {
        switch family {
        case .small: SmallSessionView(state: state, attributes: attributes)
        default: LockScreenView(state: state, attributes: attributes).padding(14)
        }
    }
}

/// Two lines for a small slot: the sport's glyph and the clock, then its
/// first figure (« 2,48 km »). No ring: too small to read at a glance.
private struct SmallSessionView: View {
    let state: SessionActivityState
    let attributes: any SessionActivityContent
    @Environment(\.redactionReasons) private var redactionReasons

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Label {
                SessionClock(state: state)
                    .font(.system(.headline, design: .rounded, weight: .semibold))
            } icon: {
                Image(systemName: state.isPaused ? FouleeIcon.pause : attributes.glyph)
                    .foregroundStyle(.tint)
                    .accessibilityLabel(attributes.title(isPaused: state.isPaused))
            }
            if let headline = attributes.headlineMetric, !redactionReasons.hidesFigures(of: attributes) {
                Text(state.text(for: headline))
                    .font(.system(.footnote, design: .rounded, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .accessibilityLabel(state.spokenText(for: headline))
                    .lockScreenFigure()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .accessibilityElement(children: .combine)
    }
}

/// The compact Dynamic Island's clock, gone when iOS 27 narrows the island
/// (landscape, #1058): the glyph on the leading side is then the whole
/// compact view, as the issue asks, rather than a truncated time.
struct CompactSessionClock: View {
    let state: SessionActivityState

    var body: some View {
        if #available(iOS 27, *) {
            WidthAwareClock(state: state)
        } else {
            clock
        }
    }

    fileprivate var clock: some View {
        SessionClock(state: state)
            .font(.system(.caption, design: .rounded, weight: .semibold))
            .foregroundStyle(state.isPaused ? .secondary : .primary)
            .frame(maxWidth: 60)
    }
}

@available(iOS 27, *)
private struct WidthAwareClock: View {
    let state: SessionActivityState
    @Environment(\.isDynamicIslandLimitedInWidth) private var isLimited

    var body: some View {
        if !isLimited {
            CompactSessionClock(state: state).clock
        }
    }
}

/// The outing's clock, ticking on its own between two updates and frozen
/// during a pause.
struct SessionClock: View {
    let state: SessionActivityState

    var body: some View {
        Text(
            timerInterval: state.timerBasis...Date(timeIntervalSinceNow: 86_400),
            pauseTime: state.pausedAt,
            countsDown: false,
            showsHours: true
        )
        .monospacedDigit()
        .sessionClockAccessibility(state)
    }
}

/// The whole minutes left to the goal (#1214): a countdown the system keeps
/// to `goalReachedAt` between two updates, like the clock; the paused
/// outing's count, frozen.
struct GoalMinutesLeft: View {
    let state: SessionActivityState
    let attributes: any SessionActivityContent

    var body: some View {
        let goal = attributes.goalReachedAt(state)
        if state.isPaused || goal <= .now {
            Text(verbatim: "\(attributes.minutesLeft(state))")
                .monospacedDigit()
        } else {
            Text(
                .currentDate,
                format: .timer(countingDownIn: Date.now..<goal, showsHours: false, maxFieldCount: 1, maxPrecision: .seconds(60))
            )
            .monospacedDigit()
        }
    }
}

/// « 9 min » over « avant l'objectif » in the expanded Dynamic Island
/// (#1214), « Objectif atteint » past it.
struct GoalCountdownCell: View {
    let state: SessionActivityState
    let attributes: any SessionActivityContent

    var body: some View {
        VStack(spacing: 2) {
            if attributes.isGoalReached(state) {
                Image(systemName: FouleeIcon.check)
                    .font(.system(.headline, weight: .bold))
                Text("Objectif atteint")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            } else {
                HStack(spacing: 3) {
                    GoalMinutesLeft(state: state, attributes: attributes)
                    Text("min")
                }
                .font(.system(.headline, design: .rounded, weight: .semibold))
                Text("avant l'objectif")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(goalSpokenText(state: state, attributes: attributes))
    }
}

/// « 9 minutes avant ton objectif », « Objectif atteint ».
func goalSpokenText(state: SessionActivityState, attributes: any SessionActivityContent) -> String {
    attributes.isGoalReached(state)
        ? String(localized: "Objectif atteint")
        : String(localized: "\(attributes.minutesLeft(state)) minutes avant ton objectif")
}
