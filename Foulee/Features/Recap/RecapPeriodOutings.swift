import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// « Sorties de la semaine », « Sorties du mois » (#1215, maquette
/// `docs/design/iphone`, « Bilan »): every outing of the period under « Jour
/// par jour », grouped by day, the newest on top, each opening its detail. The
/// day picked on the rings stands out, and the list scrolls to it.
struct RecapPeriodOutings: View {
    let outings: PeriodOutings
    /// Each outing's figures, worked out with the period (#1340).
    let headlines: [WorkoutSummary.ID: [SessionFigure]]
    let recap: Recap
    let selectedDay: Date?

    @State private var showsAll = false

    /// A month shows its five newest outings first.
    private static let monthLimit = 5

    private var isWeek: Bool { recap.period.kind == .week }

    private var shownDays: [OutingDay] {
        isWeek || showsAll ? outings.days : outings.prefix(Self.monthLimit)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text(isWeek ? "Sorties de la semaine" : "Sorties du mois")
                    .font(FouleeFont.headline)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 8)
                Text(totals)
                    .font(FouleeFont.footnote)
                    .foregroundStyle(.secondary)
            }
            ForEach(shownDays) { day in
                VStack(alignment: .leading, spacing: 8) {
                    dayHeader(day)
                    ForEach(day.workouts) { workout in
                        NavigationLink(value: workout) {
                            RecapOutingRow(workout: workout, headline: headlines[workout.id] ?? [])
                        }
                        .buttonStyle(.pressable)
                    }
                }
                .id(day.day)
            }
            if !isWeek, !showsAll, outings.count > Self.monthLimit {
                Button("Voir les \(outings.count) sorties") {
                    withAnimation(.snappy) { showsAll = true }
                }
                .font(FouleeFont.callout.weight(.semibold))
                .frame(maxWidth: .infinity)
                .padding(.top, 4)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .fouleeGlass(cornerRadius: 22)
    }

    /// « 3 sorties · 1 h 22 ».
    private var totals: String {
        let minutes = Int(outings.totalSeconds / 60)
        return String(localized: "\(outings.count) sorties · \(durationText(minutes: minutes))")
    }

    /// « Mardi 15 · 44 min · objectif tenu », in the accent when picked.
    private func dayHeader(_ day: OutingDay) -> some View {
        let ring = recap.days.first { $0.date == day.day }
        let isSelected = selectedDay.map { Calendar.current.isDate($0, inSameDayAs: day.day) } ?? false
        return HStack(spacing: 6) {
            Text(day.day.dayText.capitalized(with: .app))
                .foregroundStyle(isSelected ? AnyShapeStyle(FouleeColor.accentMid) : AnyShapeStyle(.secondary))
            if let ring, ring.minutes > 0 {
                Text(verbatim: "· \(durationText(minutes: ring.minutes))")
                    .foregroundStyle(.secondary)
                if ring.minutes >= recap.goalMinutes {
                    Text("· objectif tenu")
                        .foregroundStyle(FouleeColor.success)
                }
            }
        }
        .font(FouleeFont.footnote.weight(.semibold))
        .padding(.top, 4)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

/// One outing of the Bilan: its sport's glyph on its colour, its name and
/// duration, its hour and figures (#905), and its portions as a bar (#1215).
struct RecapOutingRow: View {
    let workout: WorkoutSummary
    /// Its figures with the sets the watch sent, read by the store (#1340).
    let headline: [SessionFigure]

    var body: some View {
        let tint = workout.activity.tint
        HStack(alignment: .top, spacing: 12) {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(tint.opacity(0.18))
                .frame(width: 40, height: 40)
                .overlay {
                    Image(systemName: workout.activityIcon)
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundStyle(tint)
                }
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline) {
                    Text(workout.activityLabel)
                        .font(FouleeFont.headline)
                        .foregroundStyle(.primary)
                    Spacer(minLength: 4)
                    Text(durationText(minutes: Int(workout.durationSeconds / 60)))
                        .scaledNumericFont(size: 17, weight: .semibold)
                        .foregroundStyle(.primary)
                        .accessibilityLabel(spokenDurationText(seconds: workout.durationSeconds))
                }
                Text(line(headline))
                    .font(FouleeFont.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .accessibilityLabel(line(headline, spoken: true))
                OutingLegsBar(workout: workout)
                    .frame(height: 5)
                    .padding(.top, 2)
                    .accessibilityHidden(true)
            }
        }
        .padding(12)
        .background(.background.opacity(0.35), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    /// « 12:10 · 4,2 km · ↑ 42 m »: the hour, then the figures the sport
    /// decides; never broken inside a figure.
    private func line(_ headline: [SessionFigure], spoken: Bool = false) -> String {
        ([workout.startedAt.clockText] + headline.map { spoken ? $0.spokenValue : $0.text })
            .map { $0.replacingOccurrences(of: " ", with: "\u{00A0}") }
            .joined(separator: " · ")
    }
}

/// An outing's portions as one bar, each as long as its time, in its sport's
/// colour; a single sport fills it.
struct OutingLegsBar: View {
    let workout: WorkoutSummary

    private var legs: [WorkoutSummary] { workout.legs.isEmpty ? [workout] : workout.legs }

    var body: some View {
        let total = max(legs.reduce(0) { $0 + $1.durationSeconds }, 1)
        GeometryReader { proxy in
            HStack(spacing: 3) {
                ForEach(legs) { leg in
                    Capsule()
                        .fill(leg.activity.tint)
                        .frame(width: max(4, (proxy.size.width - 3 * CGFloat(legs.count - 1)) * leg.durationSeconds / total))
                }
            }
        }
    }
}
