import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// Hero card at the top of `WorkoutDetailSheet` — the date and hours, the big
/// duration, a one-liner naming the sport and the source (issue #245), then
/// the outing's headline figures and its average heart rate (#1213): the
/// figures first, the full grid staying at the bottom.
struct WorkoutDetailHero: View {
    let detail: WorkoutDetail
    /// `SessionFigures.headline`.
    let figures: [SessionFigure]

    var body: some View {
        VStack(spacing: 10) {
            VStack(spacing: 10) {
                Text("\(dateLabel) · \(detail.summary.timeRangeText)")
                    .font(FouleeFont.footnote.weight(.semibold))
                    .foregroundStyle(FouleeColor.secondaryText)
                    .tracking(1.1)
                // The session clock's own format: hours once past the hour,
                // « 1:06:31 », never « 66:31 ».
                Text(detail.summary.durationSeconds.walkClockText)
                    .scaledNumericFont(size: 44)
                Text("\(detail.summary.activityLabel) · \(detail.summary.sourceName)")
                    .font(FouleeFont.footnote)
                    .foregroundStyle(FouleeColor.secondaryText)
                    .multilineTextAlignment(.center)
            }
            // One element: the clock alone, « 24:10 », is read as a time of day.
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(accessibilityText)
            if !tiles.isEmpty {
                FigureRow(spacing: 8, ruleHeight: 28) {
                    ForEach(tiles, id: \.caption) { tile in
                        VStack(spacing: 2) {
                            Text(tile.value)
                                .scaledNumericFont(size: 20, weight: .bold)
                                .lineLimit(1)
                                .minimumScaleFactor(0.6)
                            Text(tile.caption)
                                .font(FouleeFont.caption)
                                .foregroundStyle(FouleeColor.secondaryText)
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(tile.spoken)
                    }
                }
                .padding(.top, 8)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 22)
        .padding(.horizontal, 18)
        .fouleeGlass(cornerRadius: FouleeRadius.hero)
        .accessibilityElement(children: .contain)
    }

    private struct Tile {
        let value: String
        let caption: String
        let spoken: String
    }

    /// The headline figures, then the average heart rate when it was measured.
    private var tiles: [Tile] {
        var tiles = figures.map { Tile(value: $0.value, caption: $0.title, spoken: "\($0.spokenTitle) : \($0.spokenValue)") }
        if let bpm = detail.averageHeartRate {
            tiles.append(Tile(
                value: "\(bpm)",
                caption: String(localized: "bpm moy."),
                spoken: String(localized: "Fréquence cardiaque moyenne : \(bpm) battements par minute")
            ))
        }
        return tiles
    }

    private var accessibilityText: String {
        let summary = detail.summary
        return [
            summary.activityLabel,
            dateLabel,
            spokenDurationText(seconds: summary.durationSeconds),
            summary.timeRangeSpokenText,
            summary.sourceName
        ]
        .joined(separator: ", ")
    }

    private var dateLabel: String {
        let calendar = Calendar.current
        let date = detail.summary.startedAt
        if calendar.isDateInToday(date) { return String(localized: "Aujourd'hui") }
        if calendar.isDateInYesterday(date) { return String(localized: "Hier") }
        return date.dayText.uppercased()
    }
}
