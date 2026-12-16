import ActivityKit
import FouleeDesignSystem
import FouleeDomain
import FouleeLiveActivityModel
import SwiftUI
import WidgetKit

/// Live Activity rendered while a session is active. Its surfaces:
/// - Lock Screen / banner: full row with timer + ring + counters
/// - Watch Smart Stack and CarPlay (`.small`, #1058): glyph, timer, first figure
/// - Dynamic Island compact: activity icon left, elapsed right; the icon
///   alone when iOS 27 narrows the island in landscape (#1058)
/// - Dynamic Island expanded: timer + km and climb + steps + kcal
/// - Dynamic Island minimal: activity icon
///
/// The copy, the glyph and the figures follow the outing's sport (#225,
/// #732): a run announces itself as a run, and a sport without a distance
/// draws none. This extension has no app-group entitlement, so the attributes
/// are the only channel that carries it — the title, the glyph and the figures
/// are derived there, once, so the places below cannot disagree.
///
/// Generic over the attributes type: `SessionActivityAttributes` for every new
/// activity, `WalkActivityAttributes` for one left running by a build before
/// #732, drawn the same way.
struct SessionLiveActivity<Attributes: ActivityAttributes & SessionActivityContent>: Widget
where Attributes.ContentState == SessionActivityState {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: Attributes.self) { context in
            SessionActivityContentView(state: context.state, attributes: context.attributes)
                .environment(\.hidesFiguresWhenLocked, context.attributes.hidesFiguresWhenLocked)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label {
                        SessionClock(state: context.state)
                            .font(.system(.title2, design: .rounded, weight: .semibold))
                    } icon: {
                        Image(systemName: context.state.isPaused ? FouleeIcon.pause : context.attributes.glyph)
                            .foregroundStyle(.tint)
                    }
                }
                DynamicIslandExpandedRegion(.trailing) {
                    VStack(alignment: .trailing, spacing: 1) {
                        if let headline = context.attributes.headlineMetric {
                            Text(context.state.text(for: headline))
                                .font(.system(.title3, design: .rounded, weight: .semibold))
                                .monospacedDigit()
                                .accessibilityLabel(context.state.spokenText(for: headline))
                        }
                        // A run's pace under its distance (#1214).
                        if context.attributes.showsPace {
                            Text(context.state.paceText ?? "—")
                                .font(.caption2)
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                                .accessibilityLabel(context.state.spokenPaceText)
                        }
                        // A ride's average speed under its distance (#750).
                        if context.attributes.showsSpeed, let speed = context.state.averageSpeedText {
                            Text(speed)
                                .font(.caption2)
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                                .accessibilityLabel(context.state.spokenAverageSpeedText ?? speed)
                        }
                        // The climb under the headline, when there is one
                        // (issue #576); never in the compact views.
                        if context.attributes.showsElevation,
                           let elevation = context.state.elevation, let text = elevation.text {
                            Text(text)
                                .font(.caption2)
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                                .accessibilityLabel(elevation.spokenText ?? text)
                        }
                    }
                    .lockScreenFigure()
                    .environment(\.hidesFiguresWhenLocked, context.attributes.hidesFiguresWhenLocked)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    HStack {
                        // A run's pace in the steps' place (#1214).
                        if context.attributes.showsPace {
                            statCell(
                                value: context.state.paceText?.replacingOccurrences(of: "/km", with: "") ?? "—",
                                label: String(localized: "allure /km"),
                                icon: SessionFigure.Kind.pace.icon,
                                spoken: context.state.spokenPaceText
                            )
                        }
                        ForEach(context.attributes.cellMetrics.filter { !context.attributes.showsPace || $0 != .steps }) { metric in
                            statCell(
                                value: context.state.valueText(for: metric),
                                label: metric.unit,
                                icon: metric.glyph,
                                spoken: context.state.spokenText(for: metric)
                            )
                        }
                        GoalCountdownCell(state: context.state, attributes: context.attributes)
                    }
                    .environment(\.hidesFiguresWhenLocked, context.attributes.hidesFiguresWhenLocked)
                }
            } compactLeading: {
                sessionGlyph(context)
            } compactTrailing: {
                CompactSessionClock(state: context.state)
            } minimal: {
                sessionGlyph(context)
            }
        }
        .supplementalActivityFamilies([.small])
    }

    /// The activity's glyph, or pause, named for VoiceOver by the session's
    /// title: « Ta marche », « Ta course · En pause » (issue #601).
    private func sessionGlyph(_ context: ActivityViewContext<Attributes>) -> some View {
        Image(systemName: context.state.isPaused ? FouleeIcon.pause : context.attributes.glyph)
            .foregroundStyle(.tint)
            .accessibilityLabel(context.attributes.title(isPaused: context.state.isPaused))
    }

    /// `spoken` is the whole cell for VoiceOver: « — kcal » would be read
    /// « tiret k cal » and « 30 min objectif » word by word (issue #601).
    private func statCell(value: String, label: String, icon: String, spoken: String) -> some View {
        MetricTile(
            title: label,
            value: value,
            icon: icon,
            tint: .secondary,
            shape: .compact,
            size: .small,
            speech: .spoken(label: spoken, value: nil)
        )
        .lockScreenFigure()
    }
}

struct LockScreenView: View {
    let state: SessionActivityState
    let attributes: any SessionActivityContent
    @Environment(\.redactionReasons) private var redactionReasons

    private var progress: Double {
        let goalSeconds = Double(attributes.goalMinutes * 60)
        guard goalSeconds > 0 else { return 0 }
        return min(state.elapsed / goalSeconds, 1)
    }

    /// The sport's colour, on its glyph and its title (#1214).
    private var sportTint: Color { attributes.activity?.tint ?? .primary }

    var body: some View {
        HStack(spacing: 14) {
            ring
            VStack(alignment: .leading, spacing: 4) {
                Label(
                    // « Ta marche » / « Ta course », « Ta sortie » for an
                    // outing the app cannot name — spelled in
                    // `SessionActivityContent` so the Dynamic Island above
                    // draws the same figure this row does.
                    attributes.title(isPaused: state.isPaused),
                    systemImage: state.isPaused ? FouleeIcon.pause : attributes.glyph
                )
                .font(.system(.callout, weight: .semibold))
                .foregroundStyle(sportTint)
                SessionClock(state: state)
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .foregroundStyle(state.isPaused ? .secondary : .primary)
                // The clock alone while the figures are hidden (#717).
                if !redactionReasons.hidesFigures(of: attributes) {
                    figures
                }
            }
            Spacer(minLength: 0)
        }
        // One element for the whole row, read in the order it is drawn.
        .accessibilityElement(children: .combine)
    }

    /// The sport's first two figures: « 5 391 pas · 2,48 km » for a walk,
    /// the calories alone for a sport without either. A ride adds its
    /// average speed: « 12,4 km · 24 km/h » (#750).
    @ViewBuilder private var figures: some View {
        Text(attributes.rowTexts(state).joined(separator: " · "))
            .font(.footnote)
            .foregroundStyle(.secondary)
            .accessibilityLabel(Text(attributes.rowSpokenTexts(state).joined(separator: ", ")))
            .lockScreenFigure()
        // Its own line: beside the steps and the distance it would
        // truncate on a small phone (issue #576).
        if attributes.showsElevation, let elevation = state.elevation, let text = elevation.text {
            Text(text)
                .font(.footnote)
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .accessibilityLabel(elevation.spokenText ?? text)
                .lockScreenFigure()
        }
    }

    /// The minutes left to the goal in the ring (#1214), « 9 » over « min »,
    /// then a check; counted down by the system, frozen by a pause.
    private var ring: some View {
        ZStack {
            GoalRing(progress: progress, lineWidth: 7, arc: .tint, track: .tint.opacity(0.15))
            if attributes.isGoalReached(state) {
                Image(systemName: FouleeIcon.check)
                    .font(.system(.title3, weight: .bold))
            } else {
                VStack(spacing: -2) {
                    GoalMinutesLeft(state: state, attributes: attributes)
                        .font(.system(.title3, design: .rounded, weight: .bold))
                    Text("min")
                        .font(.system(.caption2, design: .rounded))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .frame(width: 62, height: 62)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(goalSpokenText(state: state, attributes: attributes))
    }
}

extension RedactionReasons {
    /// Whether the outing's figures give way to its clock alone (#717): the
    /// user turned on « Masquer les chiffres » and the system is drawing the
    /// locked, privacy-redacted Live Activity.
    func hidesFigures(of attributes: any SessionActivityContent) -> Bool {
        attributes.hidesFiguresWhenLocked && contains(.privacy)
    }
}

extension View {
    /// The session clock for VoiceOver (issue #601): « 18:24 » is read as a
    /// time of day. Running, a `.relative` text the system ticks like the
    /// timer itself, « 18 min 24 s »; paused, the frozen duration in words.
    func sessionClockAccessibility(_ state: SessionActivityState) -> some View {
        accessibilityLabel(Text("Durée"))
            .accessibilityValue(
                state.isPaused
                    ? Text(spokenDurationText(seconds: state.elapsed))
                    : Text(state.timerBasis, style: .relative)
            )
    }
}
