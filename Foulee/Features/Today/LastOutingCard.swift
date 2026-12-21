import Dependencies
import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// The last outing on the home (#1208), between the stats and the water: its
/// route in miniature, each stretch in its sport's colour, the sport and the
/// duration, a bar of its portions — each with its sport's glyph, which says
/// which line of the miniature is which without the colour (#1338) — and
/// « Ce matin · 4,2 km · 286 kcal ». A tap opens its detail in a sheet of its
/// own (#1312).
///
/// The card shows at once; the route, read from Santé, takes its place in the
/// thumbnail afterwards without moving anything.
struct LastOutingCard: View {
    let outing: WorkoutSummary
    var onOpen: () -> Void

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
                OutingLegsBar(workout: outing)
                Text(subtitle)
                    .font(FouleeFont.footnote)
                    .foregroundStyle(FouleeColor.secondaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            Image(systemName: FouleeIcon.chevron)
                .font(FouleeFont.footnote.weight(.semibold))
                .foregroundStyle(FouleeColor.secondaryText)
        }
        .padding(14)
        .contentShape(Rectangle())
        .onTapGesture(perform: onOpen)
        .fouleeGlass()
        // One element for VoiceOver: the texts it draws are not separate ones
        // (the Bilan's own row says « Marche et course »).
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(outing.isOuting ? "Dernière sortie" : "Dernière séance")
        .accessibilityValue(spoken)
        .accessibilityHint("Ouvre son détail")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(.default, onOpen)
        .task(id: outing.id) {
            route = (try? await healthWorkouts.workoutDetail(outing))?.route ?? []
        }
    }

    /// The route in 64 × 64, or the sport's glyph without one.
    private var thumbnail: some View {
        let lines = RouteSketch.lines(of: route.map(\.coordinates), fitting: CGSize(width: 48, height: 48))
        return ZStack {
            RoundedRectangle(cornerRadius: FouleeRadius.inner, style: .continuous)
                .fill(FouleeColor.faint)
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
                    .foregroundStyle(outing.activity.tint)
            }
        }
        .frame(width: 64, height: 64)
    }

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
