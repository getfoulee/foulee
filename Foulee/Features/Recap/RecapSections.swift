import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// The top of a period (issues #346, #1416): « 3 h 40 d'activité », and
/// « 5/7 jours tenus » beside it — before any detail.
struct RecapPeriodHeadline: View {
    let recap: Recap
    var isRevealed = true

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline) {
                minutes
                Spacer(minLength: 8)
                daysMet
            }
            VStack(alignment: .leading, spacing: 4) {
                minutes
                daysMet
            }
        }
    }

    private var minutes: some View {
        Text("\(durationText(minutes: isRevealed ? recap.totals.minutes : 0)) d'activité")
            .font(FouleeFont.title2)
            .foregroundStyle(FouleeColor.ink)
            .contentTransition(.numericText())
            .accessibilityLabel(Text("\(spokenDurationText(minutes: recap.totals.minutes)) d'activité"))
    }

    @ViewBuilder private var daysMet: some View {
        if recap.goalDaysPlanned > 0 {
            Text("\(recap.goalDaysMet)/\(recap.goalDaysPlanned) jours tenus")
                .font(FouleeFont.subheadline)
                .foregroundStyle(FouleeColor.secondaryText)
                .accessibilityLabel(Text("\(recap.goalDaysMet) jours tenus sur \(recap.goalDaysPlanned)"))
        }
    }
}

/// The period's totals in a row under its chart (#1416): the steps, the
/// distance on foot, the sessions.
struct RecapPeriodTotals: View {
    let totals: Recap.Totals

    var body: some View {
        AdaptiveStack(
            stacked: VStackLayout(alignment: .leading, spacing: 12),
            regular: HStackLayout(alignment: .top, spacing: 12)
        ) {
            figure(totals.steps.groupedText(), label: "Pas")
            figure(totals.distanceKm.kmText(fractionDigits: 1), label: "À pied")
            figure("\(totals.outings)", label: "Séances")
        }
    }

    private func figure(_ value: String, label: LocalizedStringResource) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .tabularFont(.title2, weight: .bold)
                .foregroundStyle(FouleeColor.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(label)
                .font(FouleeFont.subheadline)
                .foregroundStyle(FouleeColor.secondaryText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(label))
        .accessibilityValue(value)
    }
}

/// This period against the one before (issue #346), one measure per row: two
/// bars on a shared scale — this period in the measure's colour, the one
/// before in grey — and the change.
///
/// It names the days it compares with (#454). A period still in progress is
/// never shown as a drop it may yet make up: behind, a row says what is left
/// to match; ahead, it keeps its rise.
struct RecapComparison: View {
    let recap: Recap
    /// Whether today falls in the period.
    let isInProgress: Bool
    var isRevealed = true

    private struct Row: Identifiable {
        var label: LocalizedStringResource
        var icon: String
        var tint: AnyShapeStyle
        var now: Double
        var before: Double
        var text: (Double) -> String

        var id: String { icon }
    }

    private var rows: [Row] {
        let now = recap.totals
        let before = recap.previous
        // The climb only when one of the two periods has one (#537): a source
        // that writes none would otherwise show two empty bars.
        let climb = now.climbMeters > 0 || before.climbMeters > 0
            ? [Row(label: "Dénivelé", icon: FouleeIcon.climb, tint: AnyShapeStyle(FouleeColor.success),
                   now: now.climbMeters, before: before.climbMeters) { "\(Int($0.rounded()).groupedText()) m" }]
            : []
        return [
            Row(label: "Minutes", icon: FouleeIcon.timer, tint: AnyShapeStyle(FouleeColor.activityGradient),
                now: Double(now.minutes), before: Double(before.minutes)) { durationText(minutes: Int($0)) },
            Row(label: "Pas", icon: FouleeIcon.footsteps, tint: AnyShapeStyle(FouleeColor.accentGradient),
                now: Double(now.steps), before: Double(before.steps)) { Int($0).groupedText() },
            Row(label: "Distance", icon: FouleeIcon.distance, tint: AnyShapeStyle(MetricID.distance.tint),
                now: now.distanceKm, before: before.distanceKm) { $0.kmText(fractionDigits: 1) }
        ] + climb + [
            Row(label: "Séances", icon: FouleeIcon.sessions, tint: AnyShapeStyle(FouleeColor.accentMid),
                now: Double(now.outings), before: Double(before.outings)) { "\(Int($0))" }
        ]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(recap.period.previous().span)
                .font(FouleeFont.footnote)
                .foregroundStyle(FouleeColor.secondaryText)
            ForEach(rows) { row in
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        Image(systemName: row.icon)
                            .foregroundStyle(row.tint)
                        Text(row.label)
                            .font(FouleeFont.footnote.weight(.semibold))
                        Spacer()
                        Text(row.text(row.now))
                            .tabularFont(.callout, weight: .bold)
                        if remaining(in: row) == nil {
                            RecapChangeChip(old: row.before, new: row.now)
                        }
                    }
                    bar(row.now, of: row, style: row.tint)
                    bar(row.before, of: row, style: AnyShapeStyle(FouleeColor.muted))
                    caption(for: row)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(accessibilityText(for: row)))
            }
        }
    }

    /// What is left to match the period before, for a period in progress
    /// behind it.
    private func remaining(in row: Row) -> Double? {
        isInProgress ? Recap.remaining(from: row.now, toMatch: row.before) : nil
    }

    private func caption(for row: Row) -> some View {
        HStack(spacing: 8) {
            Text("Avant : \(row.text(row.before))")
                .foregroundStyle(FouleeColor.secondaryText)
            if let left = remaining(in: row) {
                Spacer(minLength: 0)
                Text("Encore \(row.text(left)) pour égaler")
                    .fontWeight(.semibold)
                    .foregroundStyle(FouleeColor.accentMid)
            }
        }
        .font(FouleeFont.caption)
    }

    private func accessibilityText(for row: Row) -> LocalizedStringResource {
        guard let left = remaining(in: row) else {
            return "\(row.label) : \(row.text(row.now)), contre \(row.text(row.before)) avant"
        }
        return "\(row.label) : \(row.text(row.now)), contre \(row.text(row.before)) avant. Encore \(row.text(left)) pour égaler"
    }

    /// A bar on the row's shared scale: the larger of the two values fills it.
    private func bar(_ value: Double, of row: Row, style: AnyShapeStyle) -> some View {
        let scale = max(row.now, row.before)
        let fraction = scale > 0 && isRevealed ? value / scale : 0
        return GeometryReader { geo in
            Capsule()
                .fill(style)
                .frame(width: max(fraction * geo.size.width, value > 0 && isRevealed ? 6 : 0))
        }
        .frame(height: 8)
    }
}

/// The period's high points (issue #346): its best day, and the energy spent.
struct RecapHighlights: View {
    let recap: Recap

    var body: some View {
        HStack(spacing: 12) {
            if let best = recap.bestDay {
                tile(
                    icon: FouleeIcon.record,
                    tint: FouleeColor.warning,
                    title: "Meilleur jour",
                    value: durationText(minutes: best.minutes),
                    detail: best.date.shortDayText.capitalized(with: .app)
                )
            }
            tile(
                icon: FouleeIcon.flame,
                tint: FouleeColor.danger,
                title: "Énergie",
                value: recap.totals.calories.groupedText(),
                unit: String(localized: "kcal actives"),
                detail: String(localized: "\(recap.totals.outings) séances")
            )
        }
    }

    private func tile(
        icon: String, tint: Color, title: LocalizedStringResource, value: String, unit: String? = nil, detail: String
    ) -> some View {
        MetricTile(
            title: String(localized: title),
            value: value,
            unit: unit,
            detail: detail,
            icon: icon,
            tint: tint,
            shape: .card,
            size: .medium
        )
        .padding(14)
        .fouleeGlass()
    }
}

/// The period's water (issue #356): the daily mean against the period before,
/// and the days the goal held, in the colour of water.
struct RecapHydration: View {
    let water: RecapWater
    var isRevealed = true

    private var goalText: LocalizedStringResource {
        "Objectif de \(litres(water.goalML)) L tenu \(water.goalDaysMet) jours sur \(water.dayCount)"
    }

    private var goalRate: Double {
        water.dayCount > 0 ? Double(water.goalDaysMet) / Double(water.dayCount) : 0
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Image(systemName: FouleeIcon.water)
                    .foregroundStyle(FouleeColor.water)
                Text("\(litres(water.averageML)) L")
                    .scaledNumericFont(size: 26)
                Text("par jour en moyenne")
                    .font(FouleeFont.footnote)
                    .foregroundStyle(FouleeColor.secondaryText)
                Spacer()
                RecapChangeChip(old: Double(water.previousAverageML), new: Double(water.averageML))
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(FouleeColor.track)
                    Capsule()
                        .fill(FouleeColor.water.gradient)
                        .frame(width: geo.size.width * (isRevealed ? goalRate : 0))
                }
            }
            .frame(height: 8)
            Text(goalText)
                .font(FouleeFont.caption)
                .foregroundStyle(FouleeColor.secondaryText)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Hydratation")
        .accessibilityValue(Text(
            "\(litres(water.averageML)) litre par jour en moyenne, objectif tenu \(water.goalDaysMet) jours sur \(water.dayCount)"
        ))
    }
}

/// The period sport by sport (issue #742): one line each, drawn only when the
/// period mixed sports. A sport told by its climb shows it.
struct RecapSports: View {
    let sports: [Recap.SportTotals]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(sports) { sport in
                HStack(spacing: 10) {
                    Image(systemName: sport.activity.icon)
                        .foregroundStyle(sport.activity.tint)
                        .frame(width: 24)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(sport.activity.label)
                            .font(FouleeFont.footnote.weight(.semibold))
                        Text(Self.figures(of: sport).joined(separator: " · "))
                            .tabularFont(.caption)
                            .foregroundStyle(FouleeColor.secondaryText)
                    }
                    Spacer(minLength: 0)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: ([sport.activity.label] + Self.spokenFigures(of: sport)).joined(separator: ", ")))
            }
        }
    }

    /// « 4 séances », « 3 h 10 », « 14,2 km » for a sport that has a
    /// distance (#905), and « ↑ 640 m » for a sport told by its climb.
    static func figures(of sport: Recap.SportTotals) -> [String] {
        [
            String(localized: "\(sport.outings) séances"),
            durationText(minutes: minutes(of: sport)),
            hasDistance(sport) ? sport.distanceKm.kmText(fractionDigits: 1) : nil,
            climb(of: sport)?.text
        ].compactMap { $0 }
    }

    /// The same figures as VoiceOver says them: « 3 heures et 10 minutes »,
    /// « 14,2 kilomètres », « 640 mètres de montée ».
    static func spokenFigures(of sport: Recap.SportTotals) -> [String] {
        [
            String(localized: "\(sport.outings) séances"),
            spokenDurationText(minutes: minutes(of: sport)),
            hasDistance(sport) ? MetricID.distance.spokenText(sport.distanceKm) : nil,
            climb(of: sport)?.spokenText
        ].compactMap { $0 }
    }

    /// No « 0,0 km » for a strength session or yoga: only a sport that
    /// measures a distance, and only once it has one.
    private static func hasDistance(_ sport: Recap.SportTotals) -> Bool {
        (sport.activity.sport?.descriptor.measuresDistance ?? true) && sport.distanceKm >= 0.05
    }

    private static func minutes(of sport: Recap.SportTotals) -> Int {
        Int((sport.durationSeconds / 60).rounded())
    }

    /// The climb of a sport told by it; `Elevation` leaves out one under a
    /// metre.
    private static func climb(of sport: Recap.SportTotals) -> Elevation? {
        sport.activity.benchmarks.leadingRecord == .climb ? Elevation(ascent: sport.climbMeters, descent: 0) : nil
    }
}
