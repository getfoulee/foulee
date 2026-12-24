import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// The two shapes a shared Bilan comes in (issue #410).
enum RecapShareFormat: String, CaseIterable, Identifiable, Sendable {
    /// 4:5 — Messages, WhatsApp, a feed post.
    case portrait
    /// 9:16 — a story, full screen.
    case story

    var id: String { rawValue }

    var label: String {
        switch self {
        case .portrait: String(localized: "Portrait")
        case .story: String(localized: "Format story")
        }
    }

    /// In points; rendered at ×3, so 1080 × 1350 and 1080 × 1920 pixels.
    var size: CGSize {
        switch self {
        case .portrait: CGSize(width: 360, height: 450)
        case .story: CGSize(width: 360, height: 640)
        }
    }

    var isStory: Bool { self == .story }
}

/// The picture of a Bilan sent to friends (issue #410): the period, its
/// minutes, the days the goal held, three figures and the best day, signed
/// Foulée.
///
/// Drawn for `ImageRenderer`, not for the screen: fixed sizes rather than
/// Dynamic Type, solid fills rather than materials (a blur has nothing behind
/// it to blur off screen), and no animation — the same Bilan renders the same
/// pixels whoever shares it. Set in DM Sans like the rest of the iPhone
/// (#1440): `FouleeFont.fixed` for text, `FouleeFont.numeric` for figures.
struct RecapShareImage: View {
    let recap: Recap
    let format: RecapShareFormat
    /// Worded once, by the sheet: the body reads it a few times, each a
    /// catalog lookup.
    private let card: RecapShareCard

    init(recap: Recap, card: RecapShareCard, format: RecapShareFormat) {
        self.recap = recap
        self.format = format
        self.card = card
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Spacer(minLength: gap)
            hero
            Spacer(minLength: gap)
            RecapShareDays(recap: recap, format: format)
            Spacer(minLength: gap)
            stats
            Spacer(minLength: 10)
            footer
        }
        .padding(format.isStory ? 28 : 24)
        .frame(width: format.size.width, height: format.size.height, alignment: .topLeading)
        .background(SheetBackground())
    }

    /// Between the blocks. DM Sans's lines stand taller than the system
    /// face's (#1440): the portrait, with a month of five or six weeks, needs
    /// the room.
    private var gap: CGFloat { format.isStory ? 14 : 10 }

    private var header: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(card.heading)
                .font(FouleeFont.fixed(size: format.isStory ? 34 : 28, weight: .bold))
            Text(card.periodTitle)
                .font(FouleeFont.fixed(size: 14, weight: .semibold))
                .foregroundStyle(FouleeColor.secondaryText)
        }
    }

    private var hero: some View {
        HStack(spacing: 18) {
            ProgressRing(
                progress: recap.goalRate,
                lineWidth: format.isStory ? 12 : 10,
                gradient: FouleeColor.activityGradient,
                trackColor: FouleeColor.track
            ) {
                Text(recap.goalDaysPlanned > 0 ? "\(recap.goalDaysMet)/\(recap.goalDaysPlanned)" : "–")
                    .font(FouleeFont.numeric(size: format.isStory ? 22 : 19, weight: .bold))
            }
            .frame(width: format.isStory ? 100 : 84, height: format.isStory ? 100 : 84)
            VStack(alignment: .leading, spacing: format.isStory ? 4 : 2) {
                // No change beside the minutes (#454): on an image, nothing
                // says what it would be compared with.
                Text(card.minutes)
                    .font(FouleeFont.numeric(size: format.isStory ? 44 : 38, weight: .bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text("d'activité")
                    .font(FouleeFont.fixed(size: 14, weight: .medium))
                    .foregroundStyle(FouleeColor.secondaryText)
                if let goalLine = card.goalLine {
                    Text(goalLine)
                        .font(FouleeFont.fixed(size: 13, weight: .semibold))
                        .foregroundStyle(FouleeColor.success)
                }
            }
        }
    }

    private var stats: some View {
        HStack(spacing: 8) {
            ForEach(card.stats) { stat in
                VStack(alignment: .leading, spacing: 4) {
                    Image(systemName: stat.icon)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(FouleeColor.accentMid)
                    Text(stat.value)
                        .font(FouleeFont.numeric(size: format.isStory ? 18 : 16, weight: .bold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                    Text(stat.label)
                        .font(FouleeFont.fixed(size: 11, weight: .medium))
                        .foregroundStyle(FouleeColor.secondaryText)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(10)
                .background(.white.opacity(0.6), in: RoundedRectangle(cornerRadius: FouleeRadius.inner, style: .continuous))
            }
        }
    }

    /// The best day on the signature's line, which it left empty: a line of
    /// its own pushed a month's portrait past its frame in DM Sans (#1440).
    private var footer: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            if let bestDay = card.bestDay {
                Label(bestDay, systemImage: FouleeIcon.record)
                    .font(FouleeFont.fixed(size: format.isStory ? 15 : 13, weight: .semibold))
                    .foregroundStyle(FouleeColor.warning)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .layoutPriority(1)
            }
            ShareSignature()
        }
    }
}

/// « Foulée » in the corner of every shared picture.
struct ShareSignature: View {
    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: FouleeIcon.mixedCardio)
                .foregroundStyle(FouleeColor.accentGradient)
            Text("Foulée")
                .font(FouleeFont.fixed(size: 15, weight: .bold))
        }
        .frame(maxWidth: .infinity, alignment: .trailing)
    }
}

/// The period day by day, as the Bilan draws it — the week's seven rings or
/// the month's calendar — without the buttons, the selection or the reveal.
/// A `Grid` rather than the Bilan's lazy one: an off-screen render lays out
/// everything at once.
private struct RecapShareDays: View {
    let recap: Recap
    let format: RecapShareFormat

    var body: some View {
        switch recap.period.kind {
        case .week: week
        case .month: month
        }
    }

    private var week: some View {
        let ring: CGFloat = format.isStory ? 38 : 32
        let toCome = recap.period.daysToCome()
        return HStack(spacing: 0) {
            ForEach(Array(recap.days.enumerated()), id: \.element.id) { index, day in
                column(letter: index) {
                    RecapDayRing(day: day, goalMinutes: recap.goalMinutes, lineWidth: ring * 0.14)
                        .frame(width: ring, height: ring)
                }
            }
            ForEach(Array(toCome.enumerated()), id: \.element) { offset, _ in
                column(letter: recap.days.count + offset) {
                    UpcomingDayRing(lineWidth: ring * 0.14)
                        .frame(width: ring, height: ring)
                }
            }
        }
    }

    private func column<Ring: View>(letter index: Int, @ViewBuilder ring: () -> Ring) -> some View {
        VStack(spacing: 5) {
            ring()
            Text(Weekday.allCases[index % 7].shortLabel)
                .font(FouleeFont.fixed(size: 11, weight: .semibold))
                .foregroundStyle(FouleeColor.secondaryText)
        }
        .frame(maxWidth: .infinity)
    }

    private var month: some View {
        let ring: CGFloat = format.isStory ? 30 : 16
        return Grid(horizontalSpacing: 6, verticalSpacing: format.isStory ? 6 : 2) {
            GridRow {
                ForEach(Weekday.allCases, id: \.self) { weekday in
                    Text(weekday.shortLabel)
                        .font(FouleeFont.fixed(size: 10, weight: .semibold))
                        .foregroundStyle(FouleeColor.secondaryText)
                }
            }
            ForEach(Array(recap.calendarWeeks.enumerated()), id: \.offset) { _, week in
                GridRow {
                    ForEach(Array(week.enumerated()), id: \.offset) { _, day in
                        if let day {
                            RecapDayRing(day: day, goalMinutes: recap.goalMinutes, lineWidth: ring * 0.14)
                                .frame(width: ring, height: ring)
                        } else {
                            Color.clear.frame(width: ring, height: ring)
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity)
    }
}

/// Turns a shared picture's view into the image sent: a Bilan (issue #410)
/// or a session (#1052).
enum ShareRenderer {
    /// Light, default text size, ×3, opaque: the image looks the same from
    /// every device and every setting, and a PNG with no alpha weighs less.
    static func image(of content: some View) -> UIImage? {
        let renderer = ImageRenderer(
            content: content
                .environment(\.colorScheme, .light)
                .environment(\.dynamicTypeSize, .large)
        )
        renderer.scale = 3
        renderer.isOpaque = true
        return renderer.uiImage
    }
}
