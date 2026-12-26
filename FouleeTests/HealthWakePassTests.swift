import Dependencies
import FouleeDomain
import FouleeHealth
import Foundation
import Testing
@testable import Foulee

/// What one pass reads from Santé for each kind of wake (#1585), counted
/// with a fake: `counters` is one HealthKit query per counter and two for the
/// minutes, `streakHistory` two over 379 days, `historyStart` one, and
/// `workouts:n` one over `n` days.
@Suite("Health wake pass")
struct HealthWakePassTests {
    /// Noon, so an hour or two later is still the same day in any time zone.
    private let noon = Calendar.current.startOfDay(for: Date(timeIntervalSince1970: 1_800_000_000))
        .addingTimeInterval(12 * 3_600)

    private let activity = "counters:calories,distance,minutes,steps"

    /// An install with a snapshot in the app group and nothing else.
    nonisolated private final class Install: @unchecked Sendable {
        let defaults: UserDefaults
        let snapshot: LockedRef<WidgetSnapshot?>
        let reads = LockedRef<[String]>([])
        let reloaded = LockedRef<[[String]]>([])
        let notices = LockedRef<[SessionNotice]>([])
        let plans = LockedRef<Int>(0)
        let water = LockedRef<Int>(750)
        /// Santé refuses the history, as behind a locked screen.
        let historyRefused = LockedRef(false)

        init(snapshot: WidgetSnapshot?) {
            let name = "health-wake-pass-\(UUID().uuidString)"
            defaults = UserDefaults(suiteName: name)!
            defaults.removePersistentDomain(forName: name)
            self.snapshot = LockedRef(snapshot)
        }
    }

    private func install(stored: Bool = true) -> Install {
        Install(snapshot: stored ? WidgetSnapshot(
            steps: 4_000, stepsGoal: 6_000, minutes: 10, minutesGoal: 20,
            distanceKm: 3, calories: 150, streak: 0, waterML: 500,
            day: Calendar.current.startOfDay(for: noon),
            floorSteps: 0, floorMinutes: 0, floorDistanceKm: 0
        ) : nil)
    }

    /// One pass over `kinds` at `now`, and what it read.
    @discardableResult
    private func pass(
        _ kinds: HealthWake,
        on install: Install,
        at now: Date? = nil,
        inForeground: Bool = false,
        workouts: [WorkoutSummary] = [],
        cancelledWhileReading: Bool = false
    ) async -> [String] {
        install.reads.set([])
        let reads = HealthWakeReads(
            counters: { wanted in
                if !wanted.isEmpty {
                    install.reads.set(install.reads.value + ["counters:" + wanted.map { "\($0)" }.sorted().joined(separator: ",")])
                }
                if cancelledWhileReading { withUnsafeCurrentTask { $0?.cancel() } }
                var counters = HealthKitTodaySums.Counters()
                if wanted.contains(.steps) { counters.steps = 5_000 }
                if wanted.contains(.minutes) { counters.minutes = 12 }
                if wanted.contains(.distance) { counters.distanceKm = 3.5 }
                if wanted.contains(.calories) { counters.calories = 200 }
                if wanted.contains(.water) { counters.waterML = install.water.value }
                return counters
            },
            streakHistory: {
                install.reads.set(install.reads.value + ["streakHistory"])
                return install.historyRefused.value ? nil : []
            },
            historyStart: {
                install.reads.set(install.reads.value + ["historyStart"])
                return nil
            }
        )
        let noon = noon
        // In a task of its own: a pass given up on is a cancelled task.
        await Task {
            await withDependencies {
                $0.date.now = now ?? noon
                $0.healthWorkouts.recentWorkouts = { days in
                    install.reads.set(install.reads.value + ["workouts:\(days)"])
                    return workouts
                }
                $0.notifications.scheduleSessionNotice = { install.notices.set(install.notices.value + [$0]) }
                $0.notifications.replaceHydrationReminders = { _, _ in install.plans.set(install.plans.value + 1) }
            } operation: {
                await HealthWakePass(
                    reads: reads,
                    defaults: install.defaults,
                    isForeground: { inForeground },
                    readSnapshot: { install.snapshot.value },
                    writeSnapshot: { install.snapshot.set($0) },
                    reload: { install.reloaded.set(install.reloaded.value + [$0]) },
                    broadcast: { _, _ in }
                ).run(kinds)
            }
        }.value
        return install.reads.value
    }

    private func later(_ minutes: Double) -> Date { noon.addingTimeInterval(minutes * 60) }

    // MARK: - The reads of each kind

    @Test("A steps wake reads the four activity counters, and the streak once a day")
    func steps() async {
        let install = install()
        // The day's first wake settles the streak.
        #expect(await pass(.steps, on: install) == [activity, "streakHistory", "historyStart"])
        #expect(await pass(.steps, on: install, at: later(60)) == [activity])
        #expect(install.snapshot.value?.steps == 5_000)
        #expect(install.snapshot.value?.waterML == 500)
    }

    @Test("A water wake reads the water alone")
    func water() async {
        let install = install()
        await pass(.steps, on: install)
        #expect(await pass(.water, on: install, at: later(5)) == ["counters:water"])
        #expect(install.snapshot.value?.waterML == 750)
        #expect(install.reloaded.value.last == [WidgetKind.hydration])
    }

    @Test("A session wake reads the activity, the streak, and two days of sessions when none is news")
    func workouts() async {
        let install = install()
        await pass(.steps, on: install)
        #expect(await pass(.workouts, on: install, at: later(60))
            == [activity, "streakHistory", "historyStart", "workouts:2"])
        // A burst within the throttle keeps the stored streak.
        #expect(await pass(.workouts, on: install, at: later(62)) == [activity, "workouts:2"])
    }

    @Test("The months the announcement compares with are read only for an outing to announce")
    func announcement() async {
        let install = install()
        SessionNotifier.prepare(now: noon, defaults: install.defaults)
        await pass(.steps, on: install)
        let walk = WorkoutSummary(
            id: UUID(), startedAt: later(10), endedAt: later(50), durationSeconds: 2_400,
            distanceKm: 4, activeCalories: 0, sourceName: "Garmin Connect", activity: .walking
        )
        #expect(await pass(.workouts, on: install, at: later(60), workouts: [walk])
            == [activity, "streakHistory", "historyStart", "workouts:2", "workouts:\(SessionNotifier.daysBack)"])
        #expect(install.notices.value.count == 1)
        // Its notification gone, the same outing is two days read again.
        #expect(await pass(.workouts, on: install, at: later(75), workouts: [walk])
            == [activity, "streakHistory", "historyStart", "workouts:2"])
        #expect(install.notices.value.count == 1)
    }

    @Test("The three observers at once are one pass that reads each counter once")
    func merged() async {
        let install = install()
        await pass(.steps, on: install)
        #expect(await pass(.observers, on: install, at: later(5))
            == ["counters:calories,distance,minutes,steps,water", "workouts:2"])
        #expect(install.reloaded.value.count == 2)
    }

    @Test("The Garmin watch's snapshot reads the three counters it lifts, the refresh task all five")
    func garminAndRefresh() async {
        let install = install()
        await pass(.steps, on: install)
        #expect(await pass(.garmin, on: install, at: later(5)) == ["counters:distance,minutes,steps"])
        #expect(await pass(.refresh, on: install, at: later(10)) == ["counters:calories,distance,minutes,steps,water"])
    }

    // MARK: - What a pass leaves alone

    @Test("In the foreground the observers leave the snapshot to the home")
    func foreground() async {
        let install = install()
        let before = install.snapshot.value
        #expect(await pass(.steps, on: install, inForeground: true).isEmpty)
        #expect(await pass(.water, on: install, inForeground: true) == ["counters:water"])
        #expect(await pass(.workouts, on: install, inForeground: true) == ["workouts:2"])
        #expect(install.snapshot.value == before)
        #expect(install.reloaded.value.isEmpty)
    }

    @Test("Without a snapshot yet, only the water the reminders need is read")
    func noSnapshot() async {
        let install = install(stored: false)
        #expect(await pass(.steps, on: install).isEmpty)
        #expect(await pass(.water, on: install) == ["counters:water"])
        #expect(install.snapshot.value == nil)
    }

    @Test("The same figures read again reload no widget, and are dated")
    func unchanged() async {
        let install = install()
        await pass(.steps, on: install)
        await pass(.steps, on: install, at: later(60))
        #expect(install.reloaded.value == [WidgetKind.counters, []])
        #expect(install.snapshot.value?.writtenAt == later(60))
    }

    @Test("A pass that counted the streak dates it, and one that could not leaves its date (#1723)")
    func streakDay() async {
        let install = install()
        let today = Calendar.current.startOfDay(for: noon)
        await pass(.steps, on: install)
        #expect(install.snapshot.value?.streakDay == today)

        // The next day behind a locked screen: the water is read and
        // written, the history is refused.
        install.historyRefused.set(true)
        await pass(.water, on: install, at: noon.addingTimeInterval(24 * 3_600))
        #expect(install.snapshot.value?.waterML == 750)
        #expect(install.snapshot.value?.streakDay == today)
    }

    @Test("A pass given up on writes and reloads nothing")
    func cancelled() async {
        let install = install()
        let before = install.snapshot.value
        await pass(.observers, on: install, cancelledWhileReading: true)
        #expect(install.snapshot.value == before)
        #expect(install.reloaded.value.isEmpty)
        #expect(!install.reads.value.contains("workouts:2"))
    }

    // MARK: - The glass logged elsewhere

    @Test("A glass logged outside the app shifts the reminders, the same total does not")
    func reshift() async {
        let install = install()
        install.defaults.set(true, forKey: PreferenceKeys.hydrationEnabled)
        install.defaults.set(true, forKey: PreferenceKeys.hydrationRemindersEnabled)
        await pass(.water, on: install)
        #expect(install.plans.value == 1)
        await pass(.water, on: install, at: later(5))
        #expect(install.plans.value == 1)
        install.water.set(1_000)
        await pass(.water, on: install, at: later(10))
        #expect(install.plans.value == 2)
    }
}
