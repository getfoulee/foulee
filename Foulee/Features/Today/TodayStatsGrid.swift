import Dependencies
import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// Glass card holding the day's 4 stat blocks (pas / minutes / distance /
/// calories), each with its week below (#1206). Each block is a button that
/// opens the metric's stats.
///
/// **The day and the week together** (#1206). They were two tabs of one card
/// (#327), so the week stayed hidden until switched to, and the switch took a
/// line. Now each figure of the day carries « Semaine 38 912 » under it, the
/// week summed from Monday; the day by day lives in the Bilan (#350).
struct TodayStatsGrid: View {
    var snapshot: TodaySnapshot
    /// Where each tile's statistics screen zooms from (#918).
    var zoom: Namespace.ID?
    var onSelectMetric: (MetricID) -> Void

    @Dependency(\.healthMetrics) private var healthMetrics
    /// Pas, distance and calories since Monday, with the Monday they count
    /// from; `nil` until read.
    @State private var weekRead: (monday: Date?, totals: WeekTotals)?

    private var weekTotals: WeekTotals? { weekRead?.totals }

    var body: some View {
        AdaptiveGrid(columns: 2, accessibilityColumns: 1, spacing: 18) {
            tiles
        }
        .padding(18)
        .fouleeGlass(cornerRadius: 24)
        // Again whenever the day's figures move: today is part of the week, so
        // a step taken now has to reach its total too.
        .task(id: snapshot) {
            let monday = ISOWeek.days(containing: snapshot.date).first
            // A read that fails, or that the next refresh cuts short, keeps
            // the week's last totals on screen instead of flashing « — »
            // (#1318); a new week drops them.
            let totals = await loadWeekTotals()
            guard !Task.isCancelled else { return }
            if let totals {
                weekRead = (monday, totals)
            } else if weekRead?.monday != monday {
                weekRead = nil
            }
        }
    }

    @ViewBuilder
    private var tiles: some View {
        // Minutes are known at once — the snapshot already holds the week's —
        // and read as a duration, « 1 h 05 » rather than « 65 min » (#366).
        // The three others wait for HealthKit, and say « — » rather than a
        // zero that would read as a real total.
        let weekMinutes = snapshot.weekMinutes.reduce(0, +)
        tile(
            .steps,
            snapshot.steps.groupedText(),
            sub: "/ \(snapshot.stepsGoal.groupedText())",
            spoken: String(localized: "\(snapshot.steps.groupedText()) sur \(snapshot.stepsGoal.groupedText())"),
            week: weekTotals.map { $0.steps.groupedText() }
        )
        tile(
            .minutes,
            "\(snapshot.minutes)",
            sub: "/ \(snapshot.minutesGoal)",
            spoken: String(localized: "\(snapshot.minutes) minutes sur \(snapshot.minutesGoal)"),
            week: durationText(minutes: weekMinutes),
            spokenWeek: spokenDurationText(minutes: weekMinutes)
        )
        tile(
            .distance,
            snapshot.distanceKm.kmText(fractionDigits: 1),
            week: weekTotals.map { $0.distanceKm.kmText(fractionDigits: 1) }
        )
        tile(.calories, snapshot.calories.groupedText(), sub: "kcal", week: weekTotals.map { $0.calories.groupedText() })
    }

    /// A metric's tile, its week under it (#1206): « Semaine 38 912 », the
    /// figure in semibold. « — » until Santé answers, never a zero.
    private func tile(
        _ metric: MetricID,
        _ value: String,
        sub: String? = nil,
        spoken: String? = nil,
        week: String?,
        spokenWeek: String? = nil
    ) -> some View {
        let weekText = week ?? "—"
        let day = spoken ?? [value, sub].compactMap(\.self).joined(separator: " ")
        return metricButton(metric) {
            VStack(alignment: .leading, spacing: 4) {
                MetricTile(metric, value: value, unit: sub, spokenValue: spoken)
                HStack(spacing: 4) {
                    Text("Semaine")
                        .foregroundStyle(.secondary)
                    Text(weekText)
                        .fontWeight(.semibold)
                        .monospacedDigit()
                }
                .font(.footnote)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(metric.title))
            .accessibilityValue(Text("\(day), \(spokenWeek ?? weekText) cette semaine"))
        }
    }

    /// The three daily series from Monday on, read together. A failed read
    /// leaves the tiles on « — » rather than inventing a total.
    private func loadWeekTotals() async -> WeekTotals? {
        let today = snapshot.date
        let days = WeekTotals.daysSoFar(at: today)
        async let steps = healthMetrics.metricSeries(.steps, days)
        async let distance = healthMetrics.metricSeries(.distance, days)
        async let calories = healthMetrics.metricSeries(.calories, days)
        guard let steps = try? await steps,
              let distance = try? await distance,
              let calories = try? await calories
        else { return nil }
        return WeekTotals(
            steps: Int(WeekTotals.sum(steps, weekOf: today)),
            distanceKm: WeekTotals.sum(distance, weekOf: today),
            calories: Int(WeekTotals.sum(calories, weekOf: today))
        )
    }

    private func metricButton<Content: View>(
        _ metric: MetricID,
        @ViewBuilder content: () -> Content
    ) -> some View {
        Button { onSelectMetric(metric) } label: {
            content()
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.pressable)
        .zoomSource(id: metric, in: zoom)
        .accessibilityHint("Voir les statistiques")
        .accessibilityIdentifier(TodayAccessibility.metricCard(metric))
    }
}
