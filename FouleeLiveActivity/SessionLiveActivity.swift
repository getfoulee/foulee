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
/// - Dynamic Island expanded: timer + km and climb + steps + kcal, then
///   « Pause » / « Reprendre » (#1317), as on the Lock Screen
/// - Dynamic Island minimal: activity icon
///
/// The copy, the glyph and the figures follow the outing's sport (#225,
/// #732): a run announces itself as a run, and a sport without a distance
/// draws none. This extension has no app-group entitlement, so the attributes
/// are the only channel that carries it — the title, the glyph and the figures
/// are derived there, once, so the places below cannot disagree.
///
/// Drawn in the redesign's identity (#1421): on Encre like the Home Screen
/// widgets, the clock and figures in DM Sans, a pause in Soleil, the minutes
/// left in Piste.
///
/// Past its `staleDate` (ten minutes without a word from the app: killed, or
/// the watch out of reach) the activity says so: the clock and the figures
/// dim, « Pause » goes, since nothing may be there to take it, and « Ouvre
/// Foulée » takes its place. The system does none of this by itself.
struct SessionLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: SessionActivityAttributes.self) { context in
            SessionActivityContentView(state: context.state, attributes: context.attributes, isStale: context.isStale)
                .environment(\.hidesFiguresWhenLocked, context.attributes.hidesFiguresWhenLocked)
                .activityBackgroundTint(FouleeColor.inkSurface)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label {
                        SessionClock(state: context.state)
                            .tabularFont(.title2, weight: .bold)
                    } icon: {
                        Image(systemName: context.state.isPaused ? FouleeIcon.pause : context.attributes.glyph)
                            .foregroundStyle(context.attributes.glyphTint(isPaused: context.state.isPaused))
                    }
                    .onInk()
                    .dimmed(whenStale: context.isStale)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    ExpandedSessionFigures(state: context.state, attributes: context.attributes)
                        .lockScreenFigure()
                        .environment(\.hidesFiguresWhenLocked, context.attributes.hidesFiguresWhenLocked)
                        .dimmed(whenStale: context.isStale)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    HStack {
                        ExpandedSessionCells(state: context.state, attributes: context.attributes)
                            .environment(\.hidesFiguresWhenLocked, context.attributes.hidesFiguresWhenLocked)
                            .dimmed(whenStale: context.isStale)
                        SessionTrailingControl(state: context.state, attributes: context.attributes, isStale: context.isStale)
                    }
                }
            } compactLeading: {
                sessionGlyph(context)
            } compactTrailing: {
                CompactSessionClock(state: context.state)
                    .dimmed(whenStale: context.isStale)
            } minimal: {
                sessionGlyph(context)
            }
            .keylineTint(FouleeColor.action)
        }
        .supplementalActivityFamilies([.small])
    }

    /// The activity's glyph, or pause, named for VoiceOver by the session's
    /// title: « Ta marche », « Ta course · En pause » (issue #601).
    private func sessionGlyph(_ context: ActivityViewContext<SessionActivityAttributes>) -> some View {
        Image(systemName: context.state.isPaused ? FouleeIcon.pause : context.attributes.glyph)
            .foregroundStyle(context.attributes.glyphTint(isPaused: context.state.isPaused))
            .onInk()
            .accessibilityLabel(context.attributes.title(isPaused: context.state.isPaused))
    }
}

/// The expanded Dynamic Island's trailing side: the headline figure, then a
/// run's pace, a ride's speed or the climb under it.
struct ExpandedSessionFigures: View {
    let state: SessionActivityState
    let attributes: SessionActivityAttributes

    var body: some View {
        VStack(alignment: .trailing, spacing: 1) {
            if let headline = attributes.headlineMetric {
                Text(state.text(for: headline))
                    .tabularFont(.title3, weight: .bold)
                    .foregroundStyle(FouleeColor.ink)
                    .accessibilityLabel(state.spokenText(for: headline))
            }
            // A run's pace under its distance (#1214).
            if attributes.showsPace {
                Text(state.paceText ?? "—")
                    .tabularFont(.caption2)
                    .foregroundStyle(FouleeColor.secondaryText)
                    .accessibilityLabel(state.spokenPaceText)
            }
            // A ride's average speed under its distance (#750).
            if attributes.showsSpeed, let speed = state.averageSpeedText {
                Text(speed)
                    .tabularFont(.caption2)
                    .foregroundStyle(FouleeColor.secondaryText)
                    .accessibilityLabel(state.spokenAverageSpeedText ?? speed)
            }
            // The climb under the headline, when there is one
            // (issue #576); never in the compact views.
            if attributes.showsElevation,
               let elevation = state.elevation, let text = elevation.text {
                Text(text)
                    .tabularFont(.caption2)
                    .foregroundStyle(FouleeColor.secondaryText)
                    .accessibilityLabel(elevation.spokenText ?? text)
            }
        }
        // DM Sans runs wider: a line shrinks rather than cuts at a large size.
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .onInk()
    }
}

/// The expanded Dynamic Island's bottom row: the other figures, then the
/// goal's countdown.
struct ExpandedSessionCells: View {
    let state: SessionActivityState
    let attributes: SessionActivityAttributes

    var body: some View {
        HStack {
            // A run's pace in the steps' place (#1214).
            if attributes.showsPace {
                statCell(
                    value: state.paceFigureText ?? "—",
                    label: String(localized: "allure /\(UnitSystem.current.distance.symbol)"),
                    icon: SessionFigure.Kind.pace.icon,
                    spoken: state.spokenPaceText
                )
            }
            ForEach(attributes.cellMetrics.filter { !attributes.showsPace || $0 != .steps }) { metric in
                statCell(
                    value: state.valueText(for: metric),
                    label: metric.unit,
                    icon: metric.glyph,
                    spoken: state.spokenText(for: metric)
                )
            }
            GoalCountdownCell(state: state, attributes: attributes)
        }
        .onInk()
    }

    /// `spoken` is the whole cell for VoiceOver: « — kcal » would be read
    /// « tiret k cal » and « 30 min objectif » word by word (issue #601).
    private func statCell(value: String, label: String, icon: String, spoken: String) -> some View {
        MetricTile(
            title: label,
            value: value,
            icon: icon,
            tint: FouleeColor.secondaryText,
            shape: .compact,
            size: .small,
            speech: .spoken(label: spoken, value: nil)
        )
        .lockScreenFigure()
    }
}

struct LockScreenView: View {
    let state: SessionActivityState
    let attributes: SessionActivityAttributes
    var isStale = false
    @Environment(\.redactionReasons) private var redactionReasons

    private var progress: Double { attributes.goalProgress(state) }

    var body: some View {
        HStack(spacing: 12) {
            row.dimmed(whenStale: isStale)
            // Its own element, outside the row read as one (#1317).
            SessionTrailingControl(state: state, attributes: attributes, isStale: isStale)
        }
        .onInk()
    }

    private var row: some View {
        HStack(spacing: 14) {
            ring
            VStack(alignment: .leading, spacing: 4) {
                Label(
                    // « Ta marche » / « Ta course », « Ta sortie » for an
                    // outing the app cannot name — spelled in
                    // `SessionActivityAttributes` so the Dynamic Island above
                    // draws the same figure this row does.
                    attributes.title(isPaused: state.isPaused),
                    systemImage: state.isPaused ? FouleeIcon.pause : attributes.glyph
                )
                .font(FouleeFont.callout.weight(.bold))
                .foregroundStyle(attributes.glyphTint(isPaused: state.isPaused))
                // Shrinks rather than cuts « En pause » beside the button
                // in large text (#1317).
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                SessionClock(state: state)
                    .font(FouleeFont.numeric(size: 28))
                    .foregroundStyle(state.isPaused ? FouleeColor.secondaryText : FouleeColor.ink)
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
            .font(FouleeFont.footnote)
            .foregroundStyle(FouleeColor.secondaryText)
            // A heart rate makes the row longer: it shrinks rather than cuts.
            .lineLimit(state.heartRate == nil ? nil : 1)
            .minimumScaleFactor(state.heartRate == nil ? 1 : 0.75)
            .accessibilityLabel(Text(attributes.rowSpokenTexts(state).joined(separator: ", ")))
            .lockScreenFigure()
        // Its own line: beside the steps and the distance it would
        // truncate on a small phone (issue #576).
        if attributes.showsElevation, let elevation = state.elevation, let text = elevation.text {
            Text(text)
                .font(FouleeFont.footnote)
                .foregroundStyle(FouleeColor.secondaryText)
                .accessibilityLabel(elevation.spokenText ?? text)
                .lockScreenFigure()
        }
    }

    /// The minutes left to the goal in the ring (#1214), « 9 min » over
    /// « restantes » (#1311), then a check; counted down by the system,
    /// frozen by a pause.
    private var ring: some View {
        ZStack {
            GoalRing(progress: progress, lineWidth: 7, arc: FouleeColor.minutesBright, track: FouleeColor.trackOnInk)
            if attributes.isGoalReached(state) {
                Image(systemName: FouleeIcon.check)
                    .font(.system(.title3, weight: .bold))
                    .foregroundStyle(FouleeColor.minutesBright)
            } else {
                // Inside the arc, whatever the text size.
                VStack(spacing: 0) {
                    HStack(alignment: .firstTextBaseline, spacing: 1) {
                        GoalMinutesLeft(state: state, attributes: attributes)
                            .tabularFont(.title3, weight: .bold)
                            .foregroundStyle(FouleeColor.ink)
                        Text("min")
                            .font(FouleeFont.caption2)
                            .foregroundStyle(FouleeColor.secondaryText)
                    }
                    Text("restantes")
                        .font(FouleeFont.caption2)
                        .foregroundStyle(FouleeColor.secondaryText)
                }
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .frame(width: 46)
            }
        }
        .frame(width: 62, height: 62)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(goalSpokenText(state: state, attributes: attributes))
    }
}

/// Beside the figures: « Pause » or « Reprendre » for an outing that takes
/// them (#1317), « Ouvre Foulée » for a stale one, whose figures stopped
/// coming and whose button may reach nothing.
struct SessionTrailingControl: View {
    let state: SessionActivityState
    let attributes: SessionActivityAttributes
    let isStale: Bool

    var body: some View {
        if isStale {
            Text("Ouvre Foulée")
                .font(FouleeFont.footnote.weight(.semibold))
                .foregroundStyle(FouleeColor.ink)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.7)
                .frame(width: 64)
                .onInk()
        } else if attributes.offersPause {
            OutingPauseButton(isPaused: state.isPaused)
        }
    }
}

extension RedactionReasons {
    /// Whether the outing's figures give way to its clock alone (#717): the
    /// user turned on « Masquer les chiffres » and the system is drawing the
    /// locked, privacy-redacted Live Activity.
    func hidesFigures(of attributes: SessionActivityAttributes) -> Bool {
        attributes.hidesFiguresWhenLocked && contains(.privacy)
    }
}

extension SessionActivityAttributes {
    /// The glyph's and the title's colour: Soleil on a pause, as on the
    /// outing's own Pause button (#1421), the sport's colour otherwise (#1214),
    /// Piste for an outing the app cannot name.
    func glyphTint(isPaused: Bool) -> Color {
        isPaused ? FouleeColor.pausing : activity?.labelTint ?? FouleeColor.action
    }
}

extension View {
    /// The Live Activity sits on Encre on the Lock Screen and on black in the
    /// Dynamic Island (#1421): the identity's text roles take their dark-mode
    /// shades, Ivoire for `ink`, whatever the iPhone's appearance.
    func onInk() -> some View {
        environment(\.colorScheme, .dark)
    }

    /// The clock and the figures of a stale activity, drawn back: they are
    /// the last ones told, not the outing as it stands.
    func dimmed(whenStale isStale: Bool) -> some View {
        opacity(isStale ? 0.45 : 1)
    }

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
