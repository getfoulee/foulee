import FouleeDesignSystem
import FouleeHealth
import FouleeDomain
import SwiftUI
import WidgetKit

/// Today's two daily goals at a glance — steps and activity minutes — as a
/// double progress ring. On the Lock Screen (accessory families) the system
/// renders it monochrome, so the two goals read as two concentric arcs; on the
/// Home Screen they keep their colours (Lilas steps, Piste minutes).
///
/// Since #1319 the rings are a choice of the « Statistique » widget
/// (`StatMetric.stepsAndMinutes`), so this one leaves the gallery's favoured
/// places. Its kind stays registered: a widget already on a Home or Lock
/// Screen keeps drawing. WidgetKit has no way to drop a kind from the gallery
/// while keeping the installed ones, so removing it would blank them.
struct TodayProgressWidget: Widget {
    static let kind = WidgetKind.today

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: Self.kind, provider: TodayProvider()) { entry in
            TodayProgressView(entry: entry)
                .lockScreenPrivacy()
                .containerBackground(FouleeColor.nightGradient, for: .widget)
        }
        .configurationDisplayName("Aujourd'hui Foulée")
        .description("Tes pas et tes minutes d'activité du jour, par rapport à tes objectifs.")
        .supportedFamilies(Self.families)
        .disfavoredLocations([.homeScreen, .lockScreen, .standBy, .iPhoneWidgetsOnMac, .carPlay], for: Self.families)
    }

    private static let families: [WidgetFamily] = [.accessoryCircular, .accessoryRectangular, .accessoryInline, .systemSmall]
}

/// One day's progress toward both goals.
nonisolated struct TodayEntry: TimelineEntry, Sendable {
    let date: Date
    let steps: Int
    let stepsGoal: Int
    let minutes: Int
    let minutesGoal: Int
    /// When the values were actually read (HealthKit or snapshot) — shown as
    /// a live relative stamp so staleness is visible without a reload.
    let fetchedAt: Date
    /// Which figure the circular family draws (issue #222) — the user's mode,
    /// carried in the app-group snapshot like the goals next to it.
    var activityMode: ActivityMode = .walking

    var relevance: TimelineEntryRelevance? {
        TimelineEntryRelevance(score: WidgetTimelineBuilder.relevanceScore(at: date))
    }

    static let placeholder = TodayEntry(
        date: .now, steps: 0, stepsGoal: DailyGoals.Defaults.steps, minutes: 0, minutesGoal: DailyGoals.Defaults.minutes, fetchedAt: .now
    )
}

nonisolated extension TodayEntry {
    /// One point of the timeline, against the goals of the snapshot.
    init(projecting value: WidgetProjectedValue, goals: WidgetSnapshot, fetchedAt: Date) {
        self.init(
            date: value.date,
            steps: value.steps,
            stepsGoal: goals.stepsGoal,
            minutes: value.minutes,
            minutesGoal: goals.minutesGoal,
            fetchedAt: fetchedAt,
            activityMode: goals.activityMode
        )
    }

    /// Pre-rendered zero entry at local midnight: the system swaps to it at
    /// 00:00 without a reload, so the rings never show yesterday's totals
    /// overnight.
    static func reset(at midnight: Date, goals: WidgetSnapshot) -> TodayEntry {
        TodayEntry(
            date: midnight, steps: 0, stepsGoal: goals.stepsGoal,
            minutes: 0, minutesGoal: goals.minutesGoal, fetchedAt: midnight,
            activityMode: goals.activityMode
        )
    }
}

/// Reads today's progress from the snapshot the app writes to the app group
/// (no HealthKit in the widget, so it still works while the phone is locked).
nonisolated struct TodayProvider: TimelineProvider {
    func placeholder(in context: Context) -> TodayEntry { .placeholder }

    func getSnapshot(in context: Context, completion: @escaping (TodayEntry) -> Void) {
        completion(entry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TodayEntry>) -> Void) {
        // Refresh from HealthKit when the phone is unlocked so the rings move
        // without opening the app; fall back to the snapshot when locked.
        // Daytime cadence concentrates the refresh budget on waking hours;
        // water/workouts already push instantly via background delivery.
        let box = UncheckedSendableBox(completion)
        Task {
            let snapshot = await WidgetLiveMetrics.freshSnapshot()
            // One clock sample for entries, reset and policy, so a rebuild
            // straddling midnight cannot pair stale totals with a reset
            // dated the *following* midnight.
            let now = Date.now
            box.value(Self.timeline(from: snapshot, now: now))
        }
    }

    /// The whole batch — now, interpolated future points, midnight reset —
    /// comes from this one getTimeline call: more entries, not more reloads,
    /// so the daily budget stays where WidgetRefresh put it.
    private static func timeline(from snapshot: WidgetSnapshot, now: Date) -> Timeline<TodayEntry> {
        let nextRefresh = WidgetRefresh.nextRefresh(after: now)
        let midnight = WidgetRefresh.nextMidnight(after: now)
        var entries = WidgetTimelineBuilder
            .projectedValues(counters: snapshot.counters, now: now, nextRefresh: nextRefresh, nextMidnight: midnight)
            .map { TodayEntry(projecting: $0, goals: snapshot, fetchedAt: now) }
        entries.append(.reset(at: midnight, goals: snapshot))
        return Timeline(entries: entries, policy: .after(nextRefresh))
    }

    private func entry() -> TodayEntry {
        let snapshot = (SharedStore.read() ?? .placeholder).zeroedIfStale()
        let now = Date.now
        return TodayEntry(projecting: WidgetTimelineBuilder.point(counters: snapshot.counters, at: now), goals: snapshot, fetchedAt: now)
    }
}

struct TodayProgressView: View {
    /// The activity figure for the circular family, where the symbol stands for
    /// the app rather than for a metric — so it follows the user's mode, like
    /// the app's own ring (issue #222). It comes from the app-group snapshot,
    /// which carries `activityMode` alongside the goals.
    private var activityIcon: String { entry.activityMode.icon }

    @Environment(\.widgetFamily) private var systemFamily
    @Environment(\.drawnWidgetFamily) private var drawnFamily
    private var family: WidgetFamily { drawnFamily ?? systemFamily }
    let entry: TodayEntry

    private var stepsProgress: Double {
        entry.stepsGoal > 0 ? min(Double(entry.steps) / Double(entry.stepsGoal), 1) : 0
    }
    private var minutesProgress: Double {
        entry.minutesGoal > 0 ? min(Double(entry.minutes) / Double(entry.minutesGoal), 1) : 0
    }

    var body: some View {
        content
            .widgetSummary(
                Text("Aujourd'hui"), value: spokenFigures,
                fetchedAt: showsStamp ? entry.fetchedAt : nil
            )
            .onWidgetNight()
    }

    @ViewBuilder private var content: some View {
        switch family {
        case .accessoryCircular: circularView
        case .accessoryRectangular: rectangularView
        case .accessoryInline: inlineView
        case .systemSmall: smallView
        default: inlineView
        }
    }

    /// The families that draw a `FreshnessStamp`, which VoiceOver then reads.
    private var showsStamp: Bool { family == .accessoryRectangular || family == .systemSmall }

    /// The rings say nothing to VoiceOver, and « 8 240 / 10 000 » reads its
    /// slash. The inline family shows no goal, so neither does its spoken form.
    private var spokenFigures: String {
        let showsGoals = [.accessoryCircular, .accessoryRectangular, .systemSmall].contains(family)
        return spokenDayText(
            steps: entry.steps, minutes: entry.minutes,
            goals: showsGoals ? (entry.stepsGoal, entry.minutesGoal) : nil
        )
    }

    private var circularView: some View {
        ZStack {
            AccessoryWidgetBackground()
            rings(lineWidth: 5, inset: 7)
            Image(systemName: activityIcon).font(.system(size: 10, weight: .bold))
        }
    }

    private var rectangularView: some View {
        HStack(spacing: 8) {
            rings(lineWidth: 4, inset: 5).frame(width: 34, height: 34)
            VStack(alignment: .leading, spacing: 1) {
                Label("\(entry.steps.groupedText()) / \(entry.stepsGoal.groupedText())", systemImage: MetricID.steps.glyph)
                    .lockScreenFigure()
                Label("\(entry.minutes) / \(entry.minutesGoal) min", systemImage: MetricID.minutes.glyph)
                    .lockScreenFigure()
                FreshnessStamp(fetchedAt: entry.fetchedAt).foregroundStyle(.secondary)
            }
            .font(FouleeFont.caption.weight(.semibold))
        }
    }

    private var inlineView: some View {
        Label("\(entry.steps.groupedText()) pas · \(entry.minutes) min", systemImage: MetricID.steps.glyph)
            .lockScreenFigure()
    }

    private var smallView: some View {
        VStack(alignment: .leading, spacing: 10) {
            rings(lineWidth: 9, inset: 11).frame(width: 60, height: 60)
            VStack(alignment: .leading, spacing: 4) {
                legendRow(color: MetricID.steps.brightTint,
                          value: "\(entry.steps.groupedText())", unit: "pas", accentable: true)
                legendRow(color: MetricID.minutes.brightTint,
                          value: "\(entry.minutes)", unit: "min")
                FreshnessStamp(fetchedAt: entry.fetchedAt).foregroundStyle(FouleeColor.secondaryText)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(14)
    }

    /// `accentable` matches the dot to its ring in the tinted and accented
    /// modes, where every colour is flattened (see `rings`).
    private func legendRow(color: Color, value: String, unit: LocalizedStringResource, accentable: Bool = false) -> some View {
        HStack(spacing: 6) {
            Circle().fill(color).frame(width: 7, height: 7).widgetAccentable(accentable)
            Text(value).font(FouleeFont.numeric(size: 15))
                .foregroundStyle(FouleeColor.ink)
                .lockScreenFigure()
            Text(unit).font(FouleeFont.caption2).foregroundStyle(FouleeColor.secondaryText)
        }
    }

    /// In the tinted and accented Home Screen modes (issue #601) the Lilas
    /// and the Piste both turn to one shade: the steps ring takes the accent
    /// colour and the minutes ring stays white, so the two still part.
    private func rings(lineWidth: CGFloat, inset: CGFloat) -> some View {
        ZStack {
            WidgetRing(progress: stepsProgress, lineWidth: lineWidth, gradient: FouleeColor.accentGradientOnNight)
            WidgetRing(
                progress: minutesProgress, lineWidth: lineWidth,
                gradient: FouleeColor.activityGradientOnNight, accentable: false
            )
                .padding(inset)
        }
    }
}
