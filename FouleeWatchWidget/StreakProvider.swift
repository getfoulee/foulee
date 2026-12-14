import FouleeDomain
import WidgetKit

/// Feeds the Série complication. The streak is computed on the phone (the only
/// place with full history) and synced into the shared app group, so here we
/// just read that value — no HealthKit, no recompute. The watch app reloads
/// timelines whenever a fresh value arrives; this cadence is a fallback,
/// aligned with the iPhone widgets via WidgetRefresh so both move together.
nonisolated struct StreakProvider: TimelineProvider {
    func placeholder(in context: Context) -> StreakEntry {
        .placeholder
    }

    func getSnapshot(in context: Context, completion: @escaping (StreakEntry) -> Void) {
        completion(Self.syncedEntry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<StreakEntry>) -> Void) {
        let entry = Self.syncedEntry()
        completion(Timeline(entries: [entry], policy: .after(WidgetRefresh.nextRefresh(after: .now))))
    }

    private static func syncedEntry() -> StreakEntry {
        let sync = WatchSyncStore.read()
        return StreakEntry(date: .now, streak: sync?.streak ?? 0, isAtLeast: sync?.streakIsAtLeast ?? false)
    }
}

/// The kit keeps WidgetKit out (#818): the extension declares the entry.
nonisolated extension StreakEntry: @retroactive TimelineEntry {}
