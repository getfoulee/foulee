import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// One of the goal card's two tracks (#1411): a day's figure against its
/// goal, as the screen computed them.
struct GoalTrack {
    var metric: MetricID
    /// `0...1`, or `nil` while the figure is unknown.
    var fill: Double?
    /// « 18 / 30 min », « 8 250 / 8 000 pas ».
    var text: Text
    var label: Text
    var spokenValue: Text
    var tint: Color

    /// The minutes of activity, in Piste.
    static func minutes(_ value: Int?, goal: Int) -> GoalTrack {
        GoalTrack(
            metric: .minutes,
            fill: GoalFill.fraction(value: value, goal: goal),
            text: Text("\(value?.groupedText() ?? "—") / \(goal.groupedText()) min"),
            label: Text(MetricID.minutes.title),
            spokenValue: value.map { Text("\($0) minutes sur \(goal)") } ?? Text("indisponible"),
            tint: MetricID.minutes.brightTint
        )
    }

    /// The steps, in Lilas.
    static func steps(_ value: Int?, goal: Int) -> GoalTrack {
        GoalTrack(
            metric: .steps,
            fill: GoalFill.fraction(value: value, goal: goal),
            text: Text("\(value?.groupedText() ?? "—") / \(goal.groupedText()) pas"),
            label: Text(MetricID.steps.title),
            spokenValue: value.map { Text("\($0.groupedText()) sur \(goal.groupedText())") } ?? Text("indisponible"),
            tint: MetricID.steps.brightTint
        )
    }
}

/// The goal card of the redesign (#1411): Encre, its header on top, and the
/// two tracks rising from its bottom-left corner, the minutes over the steps.
struct GoalTrackCard<Header: View>: View {
    var minutes: GoalTrack
    var steps: GoalTrack
    /// Where a figure's statistics screen zooms from (#918).
    var zoom: Namespace.ID?
    /// A figure touched: the home opens its statistics (#1607). Without it
    /// the figures are text.
    var onSelect: ((MetricID) -> Void)?
    @ViewBuilder var header: Header

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            header
                .padding([.top, .horizontal], 22)
            GoalTracks(minutes: minutes, steps: steps, zoom: zoom, onSelect: onSelect)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(FouleeColor.inkSurface)
        // The tracks run past the bottom edge: the corner cuts them.
        .clipShape(RoundedRectangle(cornerRadius: FouleeRadius.hero, style: .continuous))
        .environment(\.colorScheme, .dark)
    }
}

/// Two open curves on a dark surface, each rising from the bottom edge into a
/// level track filled to its goal, with its figure right-aligned above it and
/// a dot where the fill ends: Soleil on the way, Encre once the goal is met.
///
/// Meant for the bottom of a card that clips it: the curves start below the
/// view's bottom edge. Each figure is one VoiceOver element with its goal;
/// the drawing is silent. « Réduire les animations » makes a new fill land at
/// once. At the accessibility sizes, the figures stack above the drawing.
struct GoalTracks: View {
    var minutes: GoalTrack
    var steps: GoalTrack
    var zoom: Namespace.ID?
    var onSelect: ((MetricID) -> Void)?

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    fileprivate static let lineWidth: CGFloat = 15
    /// Between the card's trailing edge and the figures, and the tracks' end.
    fileprivate static let trailing: CGFloat = 23
    /// The figures' leading margin once stacked: the card header's.
    private static let stackedLeading: CGFloat = 22

    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            stacked
        } else {
            regular
        }
    }

    /// Each figure over its track, right-aligned, clear of the curves to
    /// their left.
    private var regular: some View {
        VStack(alignment: .trailing, spacing: 0) {
            figure(minutes)
            band(0)
            figure(steps)
                .padding(.top, 16)
            band(1)
            Color.clear.frame(height: 34)
        }
        .padding(.leading, 72)
        .padding(.trailing, Self.trailing)
        .frame(maxWidth: .infinity, alignment: .trailing)
        .backgroundPreferenceValue(TrackBands.self) { bands in
            GeometryReader { proxy in
                drawing(
                    in: proxy.size,
                    levels: [0, 1].map { bands[$0].map { proxy[$0].midY } ?? 0 },
                    edge: 0,
                    trailing: Self.trailing
                )
            }
        }
    }

    /// The figures one under the other, the drawing under them.
    private var stacked: some View {
        VStack(alignment: .leading, spacing: 8) {
            figure(minutes)
            figure(steps)
            GeometryReader { proxy in
                drawing(in: proxy.size, levels: [20, 58], edge: -Self.stackedLeading, trailing: 0)
            }
            .frame(height: 96)
        }
        .padding(.leading, Self.stackedLeading)
        .padding(.trailing, Self.trailing)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// A figure, a button when the screen opens its statistics: 44 pt of
    /// touch height around the line without moving the tracks.
    @ViewBuilder
    private func figure(_ track: GoalTrack) -> some View {
        if let onSelect {
            Button { onSelect(track.metric) } label: {
                figureText(track)
                    .padding(.vertical, 11)
                    .contentShape(Rectangle())
                    .padding(.vertical, -11)
            }
            .buttonStyle(.pressable)
            .zoomSource(id: track.metric, in: zoom)
            .accessibilityLabel(track.label)
            .accessibilityValue(track.spokenValue)
            .accessibilityHint("Voir les statistiques")
            .accessibilityIdentifier(TodayAccessibility.metricCard(track.metric))
        } else {
            figureText(track)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(track.label)
                .accessibilityValue(track.spokenValue)
        }
    }

    private func figureText(_ track: GoalTrack) -> some View {
        track.text
            .font(FouleeFont.headline)
            .foregroundStyle(FouleeColor.ink)
            // Wraps rather than shrinks or cuts a figure.
            .multilineTextAlignment(.trailing)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// The room a track's level line takes under its figure.
    private func band(_ index: Int) -> some View {
        Color.clear
            .frame(height: Self.lineWidth)
            .padding(.top, 6)
            .anchorPreference(key: TrackBands.self, value: .bounds) { [index: $0] }
    }

    /// Both tracks, from the card's leading edge, at `edge` in this space,
    /// to `trailing` points before the trailing one, where the figures end.
    /// `levels` are the heights of their level lines.
    private func drawing(in size: CGSize, levels: [CGFloat], edge: CGFloat, trailing: CGFloat) -> some View {
        let end = size.width - trailing - Self.lineWidth / 2
        let bottom = size.height + Self.lineWidth
        return ZStack {
            TrackView(course: TrackCourse(startX: edge + 10, level: levels[0], endX: end, bottom: bottom), track: minutes)
            TrackView(course: TrackCourse(startX: edge + 48, level: levels[1], endX: end, bottom: bottom), track: steps)
        }
        .accessibilityHidden(true)
    }
}

/// Where each track's level line sits, by index.
private struct TrackBands: PreferenceKey {
    static let defaultValue: [Int: Anchor<CGRect>] = [:]

    static func reduce(value: inout [Int: Anchor<CGRect>], nextValue: () -> [Int: Anchor<CGRect>]) {
        value.merge(nextValue()) { $1 }
    }
}

/// One track's course: a steep line from below the bottom edge, a bend that
/// meets the level line on its tangent, then the level line to `endX`. The
/// bend takes half the rise, so a track lower down bends tighter.
nonisolated private struct TrackCourse {
    var startX: CGFloat
    var level: CGFloat
    var endX: CGFloat
    var bottom: CGFloat

    /// The line's run per point of rise, and the bend's at its start: equal,
    /// so the two meet without a corner.
    private static let slant: CGFloat = 0.36

    var path: Path {
        let rise = max(bottom - level, 0)
        let bend = rise * 0.48
        let bendStart = CGPoint(x: startX + Self.slant * (rise - bend), y: level + bend)
        let control = CGPoint(x: bendStart.x + Self.slant * bend, y: level)
        let bendEnd = CGPoint(x: bendStart.x + 1.42 * bend, y: level)
        var path = Path()
        path.move(to: CGPoint(x: startX, y: bottom))
        path.addLine(to: bendStart)
        path.addQuadCurve(to: bendEnd, control: control)
        path.addLine(to: CGPoint(x: max(endX, bendEnd.x), y: level))
        return path
    }
}

private struct TrackView: View {
    var course: TrackCourse
    var track: GoalTrack

    var body: some View {
        let fill = track.fill ?? 0
        let style = StrokeStyle(lineWidth: GoalTracks.lineWidth, lineCap: .round)
        ZStack {
            course.path.stroke(FouleeColor.trackOnInk, style: style)
            if track.fill != nil {
                TrackFill(course: course, fill: fill)
                    .stroke(track.tint, style: style)
                TrackMarker(course: course, fill: fill)
                    .fill(fill >= 1 ? FouleeColor.inkSurface : FouleeColor.pausing)
            }
        }
        .motionAnimation(.easeOut(duration: 0.8), value: fill)
    }
}

/// The course up to `fill`, measured along its whole length.
nonisolated private struct TrackFill: Shape {
    var course: TrackCourse
    var fill: Double

    var animatableData: Double {
        get { fill }
        set { fill = newValue }
    }

    func path(in rect: CGRect) -> Path {
        course.path.trimmedPath(from: 0, to: fill)
    }
}

/// The dot where the fill ends; none before it starts.
nonisolated private struct TrackMarker: Shape {
    var course: TrackCourse
    var fill: Double

    var animatableData: Double {
        get { fill }
        set { fill = newValue }
    }

    func path(in rect: CGRect) -> Path {
        guard fill > 0, let point = course.path.trimmedPath(from: 0, to: fill).currentPoint else { return Path() }
        let radius: CGFloat = 4.2
        return Path(ellipseIn: CGRect(x: point.x - radius, y: point.y - radius, width: radius * 2, height: radius * 2))
    }
}
