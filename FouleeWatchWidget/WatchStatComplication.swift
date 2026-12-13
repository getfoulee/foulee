import FouleeDesignSystem
import FouleeHealth
import FouleeDomain
@preconcurrency import HealthKit
import AppIntents
import SwiftUI
import WidgetKit

/// A configurable watch complication: pick the metric (pas, activité, distance,
/// calories) per instance — a pedometer on the wrist, or any of today's stats.
/// Reads HealthKit on the watch (auth inherited from the app).
nonisolated enum WatchStatMetric: String, AppEnum {
    case steps
    case minutes
    case distance
    case calories

    static var typeDisplayRepresentation: TypeDisplayRepresentation {
        TypeDisplayRepresentation(name: "Statistique")
    }

    static var caseDisplayRepresentations: [WatchStatMetric: DisplayRepresentation] {
        [
            .steps: DisplayRepresentation(title: "Pas"),
            .minutes: DisplayRepresentation(title: "Activité"),
            .distance: DisplayRepresentation(title: "Distance à pied"),
            .calories: DisplayRepresentation(title: "Calories")
        ]
    }

    /// The kit's metric behind this case: its source, symbol, unit and every
    /// way of writing its figure (#721). The cases themselves stay here: an
    /// App Intent's display names must be literals in its own target, and the
    /// type keeps its name so configured complications keep their metric.
    var metricID: MetricID {
        switch self {
        case .steps: .steps
        case .minutes: .minutes
        case .distance: .distance
        case .calories: .calories
        }
    }

    var name: LocalizedStringResource {
        switch self {
        case .steps: "Pas"
        case .minutes: "Activité"
        case .distance: "À pied"
        case .calories: "Calories"
        }
    }
}

struct WatchStatIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource { "Statistique Foulée" }
    static var description: IntentDescription { "Choisis la donnée du jour à afficher." }

    @Parameter(title: "Donnée", default: .steps)
    var metric: WatchStatMetric
}

nonisolated struct WatchStatEntry: TimelineEntry {
    let date: Date
    let metric: WatchStatMetric
    let value: Double
    /// The gauge's goal, synced from the iPhone (0 = no gauge).
    let goal: Double

    static let placeholder = WatchStatEntry(
        date: .now, metric: .steps, value: 0,
        goal: MetricID.steps.gaugeGoal(syncedFrom: nil)
    )
}

nonisolated struct WatchStatProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> WatchStatEntry { .placeholder }

    func snapshot(for configuration: WatchStatIntent, in context: Context) async -> WatchStatEntry {
        await entry(for: configuration.metric)
    }

    func timeline(for configuration: WatchStatIntent, in context: Context) async -> Timeline<WatchStatEntry> {
        let metric = configuration.metric
        let goal = metric.metricID.gaugeGoal(syncedFrom: WatchSyncStore.read())
        let live = await Self.queriedTodaySum(for: metric)
        if let live { WatchComplicationCache.write(live, for: metric.rawValue) }
        // Query failed (protected data after a reboot, transient error):
        // today's last known value instead of a fake zero.
        let value = live ?? WatchComplicationCache.read(for: metric.rawValue) ?? 0
        let now = Date.now
        let nextRefresh = WidgetRefresh.nextRefresh(after: now)
        let midnight = WidgetRefresh.nextMidnight(after: now)
        // Interpolated future entries until the next reload slot — steps
        // projected (clamped below the gauge's own goal so a crossing is
        // never fabricated), the other metrics re-dated flat. Still one
        // timeline call per slot: more entries, not more reloads.
        // A cached fallback is never projected: "last known value" means
        // exactly that, not a fabricated progression from a count that may
        // be hours old — the builder then only provides the re-dated grid.
        let counters = live == nil
            ? WidgetCounters(steps: 0, stepsGoal: 0, minutes: 0, minutesGoal: 0)
            : metric.metricID.complicationCounters(value: value, goal: goal)
        var entries = WidgetTimelineBuilder
            .projectedValues(
                counters: counters,
                now: now, nextRefresh: nextRefresh, nextMidnight: midnight
            )
            .map { point in
                WatchStatEntry(
                    date: point.date, metric: metric,
                    value: live == nil ? value : metric.metricID.value(at: point),
                    goal: goal
                )
            }
        // Pre-rendered zero entry at local midnight — the system swaps to it
        // at 00:00 without a reload, so the complication never shows
        // yesterday's total overnight.
        entries.append(WatchStatEntry(date: midnight, metric: metric, value: 0, goal: goal))
        return Timeline(entries: entries, policy: .after(nextRefresh))
    }

    /// watchOS requires recommendations so the metric variants appear in the
    /// complication gallery (one preconfigured entry per metric).
    func recommendations() -> [AppIntentRecommendation<WatchStatIntent>] {
        [WatchStatMetric.steps, .minutes, .distance, .calories].map { metric in
            let intent = WatchStatIntent()
            intent.metric = metric
            return AppIntentRecommendation(intent: intent, description: Text(metric.name))
        }
    }

    private func entry(for metric: WatchStatMetric) async -> WatchStatEntry {
        WatchStatEntry(
            date: .now, metric: metric, value: await Self.todaySum(for: metric),
            goal: metric.metricID.gaugeGoal(syncedFrom: WatchSyncStore.read())
        )
    }

    private static func todaySum(for metric: WatchStatMetric) async -> Double {
        guard let live = await queriedTodaySum(for: metric) else {
            // Query failed (protected data after a reboot, transient error):
            // show today's last known value instead of a fake zero.
            return WatchComplicationCache.read(for: metric.rawValue) ?? 0
        }
        WatchComplicationCache.write(live, for: metric.rawValue)
        return live
    }

    /// nil means the query failed — distinct from a legitimate zero, so the
    /// caller knows when the cache fallback is allowed.
    private static func queriedTodaySum(for metric: WatchStatMetric) async -> Double? {
        guard HKHealthStore.isHealthDataAvailable() else { return nil }
        return await HealthKitTodaySums.sumIfAvailable(metric.metricID, store: HKHealthStore())
    }
}

struct WatchStatComplication: Widget {
    static let kind = "com.eno33.foulee.watchStatComplication"

    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: Self.kind, intent: WatchStatIntent.self, provider: WatchStatProvider()) { entry in
            WatchStatComplicationView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Statistique")
        .description("Une donnée du jour : pas, activité, distance ou calories.")
        .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

struct WatchStatComplicationView: View {
    @Environment(\.widgetFamily) private var family
    let entry: WatchStatEntry

    var body: some View {
        Group {
            switch family {
            case .accessoryCircular: circular
            case .accessoryRectangular: rectangular
            case .accessoryInline: inline
            default: inline
            }
        }
        // « 8,2k » and « kcal » are read letter by letter (issue #600).
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(entry.metric.name))
        .accessibilityValue(entry.metric.metricID.spokenText(entry.value))
    }

    private var circular: some View {
        Group {
            if entry.goal > 0 {
                Gauge(
                    value: min(entry.value / entry.goal, 1),
                    label: { Image(systemName: entry.metric.metricID.glyph) },
                    currentValueLabel: { Text(compactValue).minimumScaleFactor(0.5) }
                )
                .gaugeStyle(.accessoryCircular)
            } else {
                VStack(spacing: 1) {
                    Image(systemName: entry.metric.metricID.glyph).font(.system(size: 12, weight: .bold))
                    Text(compactValue).font(.system(size: 15, weight: .bold, design: .rounded))
                        .minimumScaleFactor(0.5)
                }
            }
        }
    }

    private var rectangular: some View {
        MetricTile(
            title: nil,
            value: valueText,
            unit: entry.metric.metricID.unit,
            icon: entry.metric.metricID.glyph,
            tint: .primary,
            shape: .card,
            size: .small
        )
    }

    private var inline: some View {
        Label("\(valueText) \(entry.metric.metricID.unit)", systemImage: entry.metric.metricID.glyph)
    }

    private var valueText: String { entry.metric.metricID.formatted(entry.value) }
    private var compactValue: String { entry.metric.metricID.compactText(entry.value) }
}
