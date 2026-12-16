import Dependencies
import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// The last outing on the home (#1208), between the stats and the water: its
/// route in miniature, each stretch in its sport's colour, the sport and the
/// duration, a bar of its legs, and « Ce matin · 4,2 km · 286 kcal ». A tap
/// opens it in the Bilan, as the line it replaces did (#913).
///
/// The card shows at once; the route, read from Santé, takes its place in the
/// thumbnail afterwards without moving anything.
struct LastOutingCard: View {
    let outing: WorkoutSummary

    @Dependency(\.healthWorkouts) private var healthWorkouts
    @Dependency(\.date) private var date
    @State private var route: [RouteSegment] = []

    var body: some View {
        HStack(spacing: 14) {
            thumbnail
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline) {
                    Text(outing.activityLabel)
                        .font(FouleeFont.headline)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Spacer(minLength: 4)
                    Text(outing.durationSeconds.walkClockText)
                        .font(FouleeFont.headline.monospacedDigit())
                }
                legsBar
                Text(subtitle)
                    .font(FouleeFont.footnote)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            Image(systemName: FouleeIcon.chevron)
                .font(FouleeFont.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
        }
        .padding(14)
        .contentShape(Rectangle())
        .onTapGesture(perform: open)
        .fouleeGlass(cornerRadius: 22)
        // One element for VoiceOver: the texts it draws are not separate ones
        // (the Bilan's own row says « Marche et course »).
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Dernière sortie")
        .accessibilityValue(spoken)
        .accessibilityHint("Ouvre son détail")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(.default, open)
        .task(id: outing.id) {
            route = (try? await healthWorkouts.workoutDetail(outing))?.route ?? []
        }
    }

    /// Opens it in the Bilan, on its detail (#913).
    private func open() {
        let interval = DateInterval(start: outing.startedAt, end: max(outing.startedAt, outing.endedAt))
        RecapRouter.shared.open(RecapRequest(kind: .week, outing: interval))
    }

    /// The route in 64 × 64, or the sport's glyph without one.
    private var thumbnail: some View {
        let lines = RouteSketch.lines(of: route.map(\.coordinates), fitting: CGSize(width: 48, height: 48))
        return ZStack {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.gray.opacity(0.12))
            if lines.contains(where: { $0.count > 1 }) {
                ZStack {
                    ForEach(Array(zip(route, lines).enumerated()), id: \.offset) { _, pair in
                        Path { $0.addLines(pair.1) }
                            .stroke(pair.0.activity.tint, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
                    }
                }
                .frame(width: 48, height: 48)
            } else {
                Image(systemName: outing.activityIcon)
                    .font(.system(size: 26, weight: .semibold))
                    .foregroundStyle(tint(of: outing.activity))
            }
        }
        .frame(width: 64, height: 64)
    }

    /// The legs, in proportion to their time, each in its sport's colour; one
    /// bar for an outing of one sport.
    private var legsBar: some View {
        let legs = outing.legs.isEmpty ? [outing] : outing.legs
        let total = max(legs.reduce(0) { $0 + $1.durationSeconds }, 1)
        return GeometryReader { geometry in
            HStack(spacing: 2) {
                ForEach(Array(legs.enumerated()), id: \.offset) { _, leg in
                    Capsule()
                        .fill(tint(of: leg.activity))
                        .frame(width: max(0, (geometry.size.width - CGFloat(legs.count - 1) * 2) * leg.durationSeconds / total))
                }
            }
        }
        .frame(height: 5)
    }

    private func tint(of activity: RecordedActivity) -> Color { activity.tint }

    /// « Ce matin · 4,2 km · 286 kcal »: the figures the sport decides (#905).
    private var subtitle: String {
        ([OutingMoment.text(of: outing.startedAt, now: date.now)] + SessionFigures.headline(of: outing).prefix(2).map(\.text))
            .joined(separator: " · ")
    }

    /// « Marche et course, 32 minutes, 4,2 kilomètres ».
    private var spoken: String {
        ([outing.activityLabel, spokenDurationText(seconds: outing.durationSeconds)]
            + SessionFigures.headline(of: outing).prefix(2).map(\.spokenValue))
            .joined(separator: ", ")
    }
}
