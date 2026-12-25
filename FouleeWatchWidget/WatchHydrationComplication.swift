import FouleeDesignSystem
import FouleeHealth
import FouleeDomain
@preconcurrency import HealthKit
import SwiftUI
import WidgetKit

/// Today's water intake vs goal as a teal ring on the watch face. Tapping it
/// opens the watch app, whose home has the hydration card and its "J'ai bu"
/// button. Water comes from the watch's HealthKit (today's data is local);
/// the goal comes from the phone-synced payload in the shared app group.
struct WatchHydrationComplication: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WatchComplicationKind.hydration, provider: WatchHydrationProvider()) { entry in
            WatchHydrationView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Hydratation")
        .description("Ton eau bue du jour, par rapport à ton objectif.")
        .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

nonisolated struct WatchHydrationEntry: TimelineEntry, Sendable {
    let date: Date
    let waterML: Int
    let goalML: Int

    static let placeholder = WatchHydrationEntry(date: .now, waterML: 0, goalML: 2_000)
}

nonisolated struct WatchHydrationProvider: TimelineProvider {
    func placeholder(in context: Context) -> WatchHydrationEntry { .placeholder }

    func getSnapshot(in context: Context, completion: @escaping (WatchHydrationEntry) -> Void) {
        let box = UncheckedSendableBox(completion)
        Task { box.value(await Self.entry()) }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<WatchHydrationEntry>) -> Void) {
        let box = UncheckedSendableBox(completion)
        Task {
            let entry = await Self.entry()
            let now = Date.now
            // Pre-rendered zero entry at local midnight — the system swaps to
            // it at 00:00 without a reload, so the ring never shows yesterday.
            let reset = WatchHydrationEntry(
                date: WidgetRefresh.nextMidnight(after: now),
                waterML: 0, goalML: entry.goalML
            )
            box.value(Timeline(entries: [entry, reset], policy: .after(WidgetRefresh.nextRefresh(after: now))))
        }
    }

    private static func entry() async -> WatchHydrationEntry {
        WatchHydrationEntry(
            date: .now,
            waterML: await todayWaterML(),
            goalML: WatchSyncStore.read()?.hydrationGoalML ?? DailyGoals.Defaults.waterML
        )
    }

    private static func todayWaterML() async -> Int {
        guard let live = await queriedTodayWaterML() else {
            // Query failed (protected data after a reboot, transient error):
            // show today's last known value instead of a fake zero.
            return Int(WatchComplicationCache.read(for: WatchComplicationCache.waterKey) ?? 0)
        }
        WatchComplicationCache.write(live, for: WatchComplicationCache.waterKey)
        return Int(live)
    }

    /// nil means the query failed — distinct from a legitimate zero, so the
    /// caller knows when the cache fallback is allowed.
    private static func queriedTodayWaterML() async -> Double? {
        guard HKHealthStore.isHealthDataAvailable() else { return nil }
        return await HealthKitTodaySums.sumIfAvailable(
            .dietaryWater, unit: .literUnit(with: .milli), store: HKHealthStore()
        )
    }
}

struct WatchHydrationView: View {
    @Environment(\.widgetFamily) private var family
    let entry: WatchHydrationEntry

    private var progress: Double {
        entry.goalML > 0 ? min(Double(entry.waterML) / Double(entry.goalML), 1) : 0
    }

    var body: some View {
        Group {
            switch family {
            case .accessoryCircular: circular
            case .accessoryRectangular: rectangular
            case .accessoryInline: inline
            default: inline
            }
        }
        // « 0,9 / 2 L » is read « 0,9 barre oblique 2 L » (issue #600).
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Hydratation")
        .accessibilityValue(spokenHydrationText(intakeML: entry.waterML, goalML: entry.goalML))
    }

    private var circular: some View {
        Gauge(
            value: progress,
            label: { Image(systemName: FouleeIcon.water) },
            currentValueLabel: {
                Text(verbatim: volumeValue(millilitres: entry.waterML)).minimumScaleFactor(0.5)
            }
        )
        .gaugeStyle(.accessoryCircular)
        .tint(FouleeColor.water)
    }

    /// The rectangle has room: its sizes follow the text size, on one line.
    private var rectangular: some View {
        HStack(spacing: 8) {
            Image(systemName: FouleeIcon.water)
                .scaledSystemFont(size: 20, weight: .bold)
                .foregroundStyle(FouleeColor.water)
            VStack(alignment: .leading, spacing: 0) {
                Text(verbatim: hydrationText(intakeML: entry.waterML, goalML: entry.goalML))
                    .scaledNumericFont(size: 16)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                Text("hydratation")
                    .font(FouleeFont.caption2)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var inline: some View {
        Label(hydrationText(intakeML: entry.waterML, goalML: entry.goalML), systemImage: FouleeIcon.water)
    }
}
