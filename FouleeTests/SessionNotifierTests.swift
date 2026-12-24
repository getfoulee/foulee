import Dependencies
import FouleeDomain
import Foundation
import Testing
@testable import Foulee

/// The notification of an outing that just landed (issue #529).
@Suite("Session notifier")
struct SessionNotifierTests {
    private static let start = Date(timeIntervalSince1970: 1_792_828_800)

    private func cleanDefaults() -> UserDefaults {
        let suiteName = "session-notifier-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        return defaults
    }

    private var walk: WorkoutSummary {
        WorkoutSummary(
            id: UUID(),
            startedAt: Self.start,
            endedAt: Self.start.addingTimeInterval(2_880),
            durationSeconds: 2_880,
            distanceKm: 5.2,
            activeCalories: 0,
            sourceName: "Garmin Connect",
            activity: .walking
        )
    }

    /// Runs `outingsChanged` once, `minutesAfterEnd` after the walk, and
    /// returns what reached iOS.
    private func run(
        _ defaults: UserDefaults,
        workouts: [WorkoutSummary],
        minutesAfterEnd: Double = 1,
        appGroup: UserDefaults? = nil
    ) async -> [SessionNotice] {
        let scheduled = LockedRef<[SessionNotice]>([])
        await withDependencies {
            $0.healthWorkouts.recentWorkouts = { _ in workouts }
            $0.notifications.scheduleSessionNotice = { notice in scheduled.set(scheduled.value + [notice]) }
        } operation: {
            let now = Self.start.addingTimeInterval(2_880 + minutesAfterEnd * 60)
            await SessionNotifier().outingsChanged(now: now, defaults: defaults, appGroup: appGroup)
        }
        return scheduled.value
    }

    @Test("An outing that landed is announced, once its notification has gone")
    func announcedOnce() async {
        let defaults = cleanDefaults()
        SessionNotifier.prepare(now: Self.start, defaults: defaults)
        let walk = walk
        let first = await run(defaults, workouts: [walk])
        #expect(first.map(\.title) == ["Marche enregistrée"])
        #expect(first.map(\.body) == ["5,2 km en 48 min. Le détail t'attend."])
        #expect(await run(defaults, workouts: [walk], minutesAfterEnd: 5).isEmpty)
    }

    /// Six months of sessions are what the notice compares the outing with:
    /// read only when there is one to announce (#1585).
    @Test("Two days are read first, the months of the comparisons only for an outing to announce")
    func readsTheMonthsOnlyForNews() async {
        let defaults = cleanDefaults()
        SessionNotifier.prepare(now: Self.start, defaults: defaults)
        let walk = walk
        let read = LockedRef<[Int]>([])
        func changed(_ workouts: [WorkoutSummary], minutesAfterEnd: Double) async {
            await withDependencies {
                $0.healthWorkouts.recentWorkouts = { days in
                    read.set(read.value + [days])
                    return workouts
                }
                $0.notifications.scheduleSessionNotice = { _ in }
            } operation: {
                let now = Self.start.addingTimeInterval(2_880 + minutesAfterEnd * 60)
                await SessionNotifier().outingsChanged(now: now, defaults: defaults, appGroup: nil)
            }
        }

        await changed([], minutesAfterEnd: 0)
        #expect(read.value == [HistoryPatch.days])
        await changed([walk], minutesAfterEnd: 1)
        #expect(read.value == [HistoryPatch.days, HistoryPatch.days, SessionNotifier.daysBack])
        // Announced: read again, it is two days and no more.
        await changed([walk], minutesAfterEnd: 5)
        #expect(read.value.suffix(1) == [HistoryPatch.days])
        #expect(read.value.count == 4)
    }

    @Test("« Masquer les chiffres » keeps the distance and the duration out of the notification")
    func hiddenFigures() async {
        let defaults = cleanDefaults()
        let appGroup = cleanDefaults()
        LockScreenPrivacy.write(true, to: appGroup)
        SessionNotifier.prepare(now: Self.start, defaults: defaults)
        let sent = await run(defaults, workouts: [walk], appGroup: appGroup)
        #expect(sent.map(\.title) == ["Marche enregistrée"])
        #expect(sent.map(\.body) == ["Le détail t'attend dans Foulée."])
    }

    @Test("An outing recorded on this iPhone is not announced")
    func recordedHere() async {
        let defaults = cleanDefaults()
        SessionNotifier.prepare(now: Self.start, defaults: defaults)
        let walk = walk
        SessionNotifier.recordedHere(from: walk.startedAt, to: walk.endedAt, defaults: defaults)
        #expect(await run(defaults, workouts: [walk]).isEmpty)
    }

    @Test("Nothing that ended before the first launch is announced")
    func beforeFirstLaunch() async {
        let defaults = cleanDefaults()
        SessionNotifier.prepare(now: Self.start.addingTimeInterval(3_600), defaults: defaults)
        #expect(await run(defaults, workouts: [walk], minutesAfterEnd: 20).isEmpty)
    }

    /// Turned back on, nothing that landed while off is announced.
    @Test("Turned off, nothing is sent, and the register still follows")
    func turnedOff() async {
        let defaults = cleanDefaults()
        SessionNotifier.prepare(now: Self.start, defaults: defaults)
        let preferences = UserPreferences(defaults: defaults)
        #expect(preferences.sessionNotificationsEnabled)
        preferences.sessionNotificationsEnabled = false
        #expect(PreferencesSnapshot(defaults: defaults).sessionNotificationsEnabled == false)
        let walk = walk
        #expect(await run(defaults, workouts: [walk]).isEmpty)
        preferences.sessionNotificationsEnabled = true
        #expect(await run(defaults, workouts: [walk], minutesAfterEnd: 10).isEmpty)
    }
}
