import FouleeDomain
import FouleeHealth
@preconcurrency import HealthKit
import WidgetKit

/// Feeds the Série complication. The streak is computed on the phone (the only
/// place with full history) and synced into the shared app group, so here we
/// just read that value: no recompute. The watch app reloads timelines
/// whenever a fresh value arrives, so the timeline itself only asks for the
/// day's turn, at midnight, like the iPhone widget (#1482): every twenty
/// minutes it woke the watch to read the same value again.
///
/// One figure is read here, and only while the streak would be said in danger
/// tonight (#758): the watch's own minutes. An outing recorded away from the
/// iPhone saves the streak before the iPhone knows of it.
nonisolated struct StreakProvider: TimelineProvider {
    func placeholder(in context: Context) -> StreakEntry {
        .placeholder
    }

    func getSnapshot(in context: Context, completion: @escaping (StreakEntry) -> Void) {
        let box = UncheckedSendableBox(completion)
        Task { box.value(await Self.entries(now: .now)[0]) }
    }

    /// Asked again at the evening's start too: minutes made since are then
    /// read before anything is said.
    func getTimeline(in context: Context, completion: @escaping (Timeline<StreakEntry>) -> Void) {
        let box = UncheckedSendableBox(completion)
        Task {
            let now = Date.now
            let entries = await Self.entries(now: now)
            let reload = entries.first { $0.date > now }?.date ?? WidgetRefresh.nextMidnight(after: now)
            box.value(Timeline(entries: entries, policy: .after(reload)))
        }
    }

    private static func entries(now: Date) async -> [StreakEntry] {
        guard let sync = WatchSyncStore.read() else { return [StreakEntry(date: now, streak: 0)] }
        let isGoalMet = sync.goalMetOn == Calendar.current.startOfDay(for: now)
        let entry = StreakEntry(
            date: now,
            streak: sync.streak,
            isAtLeast: sync.streakIsAtLeast,
            isPaused: !isGoalMet && sync.pause?.covers(now) == true
        )
        let start = StreakRisk.start(
            streak: sync.streak,
            isGoalMet: isGoalMet,
            activeDays: sync.activeDays,
            pause: sync.pause,
            now: now
        )
        guard start != nil, await !meetsGoal(sync.minutesGoal) else { return [entry] }
        return entry.entries(inDangerFrom: start)
    }

    /// Whether the watch's own Santé reaches the goal; a read it refuses
    /// says nothing, and the iPhone's word stands.
    private static func meetsGoal(_ minutes: Int) async -> Bool {
        guard HKHealthStore.isHealthDataAvailable() else { return false }
        let counters = await HealthKitTodaySums.counters(store: HKHealthStore(), only: [.minutes])
        return (counters.minutes ?? 0) >= minutes
    }
}

/// The kit keeps WidgetKit out (#818): the extension declares the entry.
nonisolated extension StreakEntry: @retroactive TimelineEntry {
    public var relevance: TimelineEntryRelevance? { TimelineEntryRelevance(score: relevanceScore) }
}
