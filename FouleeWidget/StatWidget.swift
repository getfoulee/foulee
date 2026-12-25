import AppIntents
import FouleeDesignSystem
import FouleeHealth
import FouleeDomain
import SwiftUI
import WidgetKit

/// Which daily stat a configurable Stat widget shows. Picked per-widget, so
/// the user can drop one as a step "pedometer" and others for distance,
/// calories or activity minutes — or both goals as two rings, which was the
/// separate « Aujourd'hui » widget until #1319.
nonisolated enum StatMetric: String, AppEnum {
    case steps
    case minutes
    case distance
    case calories
    /// Steps and activity minutes against their goals, as two rings.
    case stepsAndMinutes

    static var typeDisplayRepresentation: TypeDisplayRepresentation {
        TypeDisplayRepresentation(name: "Statistique")
    }

    static var caseDisplayRepresentations: [StatMetric: DisplayRepresentation] {
        [
            .steps: DisplayRepresentation(title: "Pas"),
            .minutes: DisplayRepresentation(title: "Activité"),
            .distance: DisplayRepresentation(title: "Distance à pied"),
            .calories: DisplayRepresentation(title: "Calories"),
            .stepsAndMinutes: DisplayRepresentation(title: "Pas et minutes d'activité")
        ]
    }

    /// The kit's metric behind this case, which holds its symbol, its source
    /// and every way of writing its figure (#721). The cases themselves stay
    /// here: an App Intent's display names must be literals in its own target.
    /// The two rings are no single metric: `nil`.
    var metricID: MetricID? {
        switch self {
        case .steps: .steps
        case .minutes: .minutes
        case .distance: .distance
        case .calories: .calories
        case .stepsAndMinutes: nil
        }
    }
}

struct StatWidgetIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource { "Statistique Foulée" }
    static var description: IntentDescription { "Choisis la donnée du jour à afficher." }

    @Parameter(title: "Donnée", default: .steps)
    var metric: StatMetric
}

nonisolated struct StatEntry: TimelineEntry {
    let date: Date
    let metric: StatMetric
    let value: Double
    let goal: Double
    /// When the value was measured (`WidgetSnapshot.writtenAt`), shown as a
    /// live relative stamp so its age is visible without a reload; `nil`
    /// when nobody recorded it.
    let measuredAt: Date?
    /// Both goals, drawn as rings, when the widget shows `.stepsAndMinutes`.
    var day: TodayEntry?

    var relevance: TimelineEntryRelevance? {
        TimelineEntryRelevance(score: WidgetRefresh.relevanceScore(at: date))
    }
}

/// Reads the chosen stat from the snapshot the app writes to the app group.
nonisolated struct StatProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> StatEntry {
        StatEntry(date: .now, metric: .steps, value: 0, goal: Double(DailyGoals.Defaults.steps), measuredAt: nil)
    }

    func snapshot(for configuration: StatWidgetIntent, in context: Context) async -> StatEntry {
        entry(for: configuration.metric)
    }

    func timeline(for configuration: StatWidgetIntent, in context: Context) async -> Timeline<StatEntry> {
        // Live HealthKit when unlocked, snapshot fallback when locked.
        // Daytime cadence — see WidgetRefresh.
        let snapshot = await WidgetLiveMetrics.freshSnapshot()
        // The figure as measured until the next reload, then the midnight
        // reset.
        let timeline = CountersTimeline.make(now: .now, snapshot: snapshot)
        return Timeline(
            entries: timeline.slots.map { Self.entry(for: configuration.metric, at: $0.date, snapshot: $0.value) },
            policy: .after(timeline.reloadAt)
        )
    }

    private func entry(for metric: StatMetric) -> StatEntry {
        Self.entry(for: metric, at: .now, snapshot: (SharedStore.read() ?? .placeholder).zeroedIfStale())
    }

    private static func entry(for metric: StatMetric, at date: Date, snapshot: WidgetSnapshot) -> StatEntry {
        guard let metricID = metric.metricID else {
            return StatEntry(
                date: date, metric: metric, value: 0, goal: 0, measuredAt: snapshot.writtenAt,
                day: TodayEntry(date: date, snapshot: snapshot)
            )
        }
        return StatEntry(
            date: date, metric: metric,
            value: metricID.value(in: snapshot),
            goal: metricID.gaugeGoal(stepsGoal: snapshot.stepsGoal, minutesGoal: snapshot.minutesGoal),
            measuredAt: snapshot.writtenAt
        )
    }
}

struct StatWidget: Widget {
    static let kind = WidgetKind.stat

    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: Self.kind, intent: StatWidgetIntent.self, provider: StatProvider()) { entry in
            StatWidgetView(entry: entry)
                .lockScreenPrivacy()
                .containerBackground(FouleeColor.nightGradient, for: .widget)
        }
        .configurationDisplayName("Statistique Foulée")
        .description("Une donnée du jour, ou tes pas et tes minutes d'activité en anneaux.")
        .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline, .systemSmall])
    }
}

/// The rings of both goals, or the one figure picked.
struct StatWidgetView: View {
    let entry: StatEntry
    /// The locale the figures are written in: the app's, a picture's own in
    /// the snapshot tests. The distance's unit is its system's.
    var locale: Locale = .app

    var body: some View {
        if let day = entry.day {
            TodayProgressView(entry: day)
        } else if let metric = entry.metric.metricID {
            StatFigureView(entry: entry, metric: metric, locale: locale).onWidgetNight()
        }
    }
}

private struct StatFigureView: View {
    @Environment(\.widgetFamily) private var systemFamily
    @Environment(\.drawnWidgetFamily) private var drawnFamily
    private var family: WidgetFamily { drawnFamily ?? systemFamily }
    let entry: StatEntry
    let metric: MetricID
    let locale: Locale
    private var distanceUnit: DistanceUnit { UnitSystem(locale: locale).distance }

    var body: some View {
        content.widgetSummary(summaryLabel, value: spokenValue, measuredAt: showsStamp ? entry.measuredAt : nil)
    }

    @ViewBuilder private var content: some View {
        switch family {
        case .accessoryCircular: circular
        case .accessoryRectangular: rectangular
        case .accessoryInline: inline
        case .systemSmall: small
        default: inline
        }
    }

    /// The families that draw a `FreshnessStamp`, which VoiceOver then reads.
    private var showsStamp: Bool { family == .accessoryRectangular || family == .systemSmall }

    private var summaryLabel: Text { Text(metric.title) }

    /// « 8 240 pas sur 10 000 pas », « 4,2 kilomètres »: « 4,2k » and
    /// « 8 240 / 10 000 » are read as written (issue #601).
    private var spokenValue: String {
        hasGoal ? metric.spokenText(entry.value, goal: entry.goal) : metric.spokenText(entry.value)
    }

    private var circular: some View {
        Group {
            if hasGoal {
                Gauge(
                    value: progress,
                    label: { Image(systemName: icon) },
                    currentValueLabel: { Text(compactValue).minimumScaleFactor(0.5).lockScreenFigure() }
                )
                .gaugeStyle(.accessoryCircular)
            } else {
                ZStack {
                    AccessoryWidgetBackground()
                    VStack(spacing: 1) {
                        Image(systemName: icon).font(.system(size: 11, weight: .bold))
                        Text(compactValue).font(FouleeFont.numeric(size: 15))
                            .minimumScaleFactor(0.5)
                            .lockScreenFigure()
                    }
                }
            }
        }
    }

    private var rectangular: some View {
        VStack(alignment: .leading, spacing: 0) {
            MetricTile(
                title: String(localized: label),
                value: valueText,
                unit: hasGoal ? "/ \(goalText)" : nil,
                icon: icon,
                tint: .primary,
                shape: .card,
                size: .small
            )
            .lockScreenFigure()
            FreshnessStamp(measuredAt: entry.measuredAt).foregroundStyle(.secondary)
        }
    }

    private var inline: some View {
        Label { Text(inlineText).lockScreenFigure() } icon: { Image(systemName: icon) }
    }

    private var small: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Image(systemName: icon).font(.system(size: 18, weight: .bold)).foregroundStyle(tint)
                    .widgetAccentable()
                Spacer()
                if hasGoal {
                    Text("/ \(goalText)").tabularFont(.caption, weight: .semibold)
                        .foregroundStyle(FouleeColor.secondaryText)
                        .lockScreenFigure()
                }
            }
            Spacer(minLength: 4)
            Text(valueText)
                .font(FouleeFont.numeric(size: 42))
                .minimumScaleFactor(0.5).lineLimit(1)
                .foregroundStyle(FouleeColor.ink)
                .lockScreenFigure()
            Text(label).font(FouleeFont.caption.weight(.semibold)).foregroundStyle(FouleeColor.secondaryText)
            FreshnessStamp(measuredAt: entry.measuredAt).foregroundStyle(FouleeColor.secondaryText)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(14)
    }

    // MARK: - Per-metric formatting

    private var hasGoal: Bool { entry.goal > 0 }
    private var progress: Double { entry.goal > 0 ? min(entry.value / entry.goal, 1) : 0 }

    private var icon: String { metric.glyph }

    /// The value and its unit, one phrase per metric so the unit is translated
    /// with the number around it.
    private var inlineText: LocalizedStringResource {
        switch metric {
        case .steps: "\(valueText) pas"
        case .minutes: "\(valueText) min"
        case .distance: "\(valueText) \(distanceUnit.symbol)"
        case .calories: "\(valueText) kcal"
        }
    }

    private var label: LocalizedStringResource {
        switch metric {
        case .steps: "pas aujourd'hui"
        case .minutes: "min d'activité"
        case .distance: distanceUnit == .miles ? "miles" : "kilomètres"
        case .calories: "calories"
        }
    }

    private var tint: Color { metric.brightTint }

    private var valueText: String { metric.formatted(entry.value, locale: locale) }
    private var goalText: String { metric.formatted(entry.goal, locale: locale) }
    /// Shorter form for the tight Lock Screen circle (e.g. `4,2k`).
    private var compactValue: String { metric.compactText(entry.value, locale: locale) }
}
