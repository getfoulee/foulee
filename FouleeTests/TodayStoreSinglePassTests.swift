import Dependencies
import FouleeDomain
import Foundation
import Testing
@testable import Foulee

/// Every read asked of Santé, by name and reach.
nonisolated private final class SinglePassReadLog: @unchecked Sendable {
    private let lock = NSLock()
    private var reads: [String] = []
    func note(_ read: String) { lock.withLock { reads.append(read) } }
    /// The reads so far, sorted: the pass runs them side by side.
    var all: [String] { lock.withLock { reads.sorted() } }
    func clear() { lock.withLock { reads = [] } }
}

/// Santé as the tests set it: minutes by days ago, and the sessions.
private struct SinglePassHealth: Sendable {
    let log = SinglePassReadLog()
    let minutes = LockedRef(StreakTestSupport.walkedDays(Array(0...10)))
    let workouts = LockedRef<[WorkoutSummary]>([])

    var metrics: HealthMetricsClient {
        let windowed = StreakTestSupport.windowed { [minutes] in minutes.value }
        return HealthMetricsClient(
            requestAuthorization: { true },
            requestSportAuthorization: { [log] _ in
                log.note("sportAuthorization")
                return false
            },
            todayMetrics: { [log, minutes] in
                log.note("todayMetrics")
                return HealthMetrics(steps: 4_000, distanceKm: 3, activeMinutes: minutes.value[0] ?? 0, activeCalories: 150)
            },
            dailyMinutes: { [log] daysBack in
                log.note("dailyMinutes(\(daysBack))")
                return try await windowed(daysBack)
            },
            historyStart: { [log] in
                log.note("historyStart")
                return nil
            },
            metricSeries: { [log] metric, daysBack in
                log.note("metricSeries(\(metric), \(daysBack > HistoryPatch.days ? "periods" : "recent"))")
                return []
            },
            garminStatus: { [log] in
                log.note("garminStatus")
                return GarminStatus()
            }
        )
    }

    var sessions: HealthWorkoutsClient {
        var client = HealthWorkoutsClient.testValue
        client.recentWorkouts = { [log, workouts] daysBack in
            log.note("recentWorkouts(\(daysBack > HistoryPatch.days ? "periods" : "recent"))")
            @Dependency(\.date.now) var now
            guard let window = Calendar.current.recentDays(daysBack, endingOn: now) else { return [] }
            return workouts.value.filter { window.contains($0.startedAt) }
        }
        return client
    }
}

/// The home reads Santé in one pass (#1583): `TodayStore.refresh` fills the
/// figures, the week and the last outing, a signal reads two days instead of
/// the whole history (#740), and the forecast lands on its own.
@Suite("TodayStore single pass")
struct TodayStoreSinglePassTests {
    /// What a signal reads: today's figures and two days, nothing further back.
    private static let signalReads = [
        "dailyMinutes(\(HistoryPatch.days))", "garminStatus", "recentWorkouts(recent)", "sportAuthorization", "todayMetrics",
    ]

    /// What a whole pass reads: the history, and the periods of the week and the month.
    private static let wholeReads = [
        "dailyMinutes(\(StreakCalculator.historyWindowDays))", "garminStatus", "historyStart",
        "metricSeries(calories, periods)", "metricSeries(distance, periods)", "metricSeries(steps, periods)",
        "recentWorkouts(periods)", "sportAuthorization", "todayMetrics",
    ]

    private static func session(startedAt: Date, minutes: Double = 30) -> WorkoutSummary {
        WorkoutSummary(
            id: UUID(),
            startedAt: startedAt,
            endedAt: startedAt.addingTimeInterval(minutes * 60),
            durationSeconds: minutes * 60,
            distanceKm: 2.4,
            activeCalories: 130,
            sourceName: "Foulée",
            activity: .walking
        )
    }

    private func withHealth(
        _ health: SinglePassHealth,
        now: LockedRef<Date> = LockedRef(referenceNoon),
        operation: () async throws -> Void
    ) async rethrows {
        try await withDependencies {
            $0.date = DateGenerator { now.value }
            $0.healthMetrics = health.metrics
            $0.healthWorkouts = health.sessions
        } operation: {
            try await operation()
        }
    }

    // MARK: - What a pass reads

    @Test("The first pass reads everything once, a signal reads two days")
    func signalReadsTwoDays() async throws {
        let health = SinglePassHealth()
        try await withHealth(health) {
            let store = try StreakTestSupport.everyDayStore(recap: RecapStore())
            await store.refresh()
            #expect(health.log.all == Self.wholeReads)

            health.log.clear()
            await store.refresh()
            #expect(health.log.all == Self.signalReads)
        }
    }

    @Test("Two days over the history held give what a whole read gives")
    func patchedPassEqualsAWholeRead() async throws {
        let health = SinglePassHealth()
        try await withHealth(health) {
            let store = try StreakTestSupport.everyDayStore(recap: RecapStore())
            // Yesterday not synced yet: the streak is today's alone.
            health.minutes.set(StreakTestSupport.walkedDays([0] + Array(2...10)))
            await store.refresh()
            #expect(store.snapshot?.streak == 1)

            // The watch syncs yesterday evening, and today moves.
            health.minutes.set(StreakTestSupport.walkedDays(Array(0...10)).merging([0: 41]) { _, new in new })
            health.log.clear()
            await store.refresh()
            #expect(health.log.all == Self.signalReads)

            let fresh = try StreakTestSupport.everyDayStore(recap: RecapStore())
            await fresh.refresh()
            #expect(store.snapshot?.streak == 11)
            #expect(store.snapshot?.streak == fresh.snapshot?.streak)
            #expect(store.snapshot?.bestStreak == fresh.snapshot?.bestStreak)
            #expect(store.snapshot?.weekMinutes == fresh.snapshot?.weekMinutes)
            #expect(store.week == fresh.week)
        }
    }

    @Test("A new day reads the whole history again")
    func newDayReadsEverything() async throws {
        let health = SinglePassHealth()
        let now = LockedRef(referenceNoon)
        try await withHealth(health, now: now) {
            let store = try StreakTestSupport.everyDayStore(recap: RecapStore())
            await store.refresh()

            now.set(Calendar.current.startOfDay(1, daysFrom: referenceNoon).addingTimeInterval(60))
            health.log.clear()
            await store.refresh()
            #expect(health.log.all == Self.wholeReads)
        }
    }

    @Test("A finished session and a return from the background read everything")
    func wholeReadIsOwed() async throws {
        let health = SinglePassHealth()
        try await withHealth(health) {
            let store = try StreakTestSupport.everyDayStore(recap: RecapStore())
            await store.refresh()

            health.log.clear()
            await store.registerFinishedWalk(SessionRecord(startedAt: referenceNoon.addingTimeInterval(-1_800)))
            #expect(health.log.all == Self.wholeReads)

            health.log.clear()
            store.didEnterBackground()
            await store.refresh()
            #expect(health.log.all == Self.wholeReads)

            health.log.clear()
            await store.refresh()
            #expect(health.log.all == Self.signalReads)
        }
    }

    // MARK: - The week and the last outing

    @Test("The pass fills the week and the last outing without any card on screen")
    func passFillsTheCards() async throws {
        let health = SinglePassHealth()
        let morning = Self.session(startedAt: referenceNoon.addingTimeInterval(-4 * 3_600))
        health.workouts.set([morning])
        try await withHealth(health) {
            let store = try StreakTestSupport.everyDayStore(recap: RecapStore())
            #expect(store.week == nil)
            await store.refresh()

            // Monday to Wednesday, each walked.
            #expect(store.week?.goalDaysMet == 3)
            #expect(store.lastOuting?.id == morning.id)
            #expect(store.monthWorkouts.map(\.id) == [morning.id])
        }
    }

    @Test("A session the watch ends shows with the signal's two days")
    func watchSessionArrivesWithASignal() async throws {
        let health = SinglePassHealth()
        try await withHealth(health) {
            let store = try StreakTestSupport.everyDayStore(recap: RecapStore())
            await store.refresh()
            #expect(store.lastOuting == nil)

            let run = Self.session(startedAt: referenceNoon.addingTimeInterval(-3_600))
            health.workouts.set([run])
            health.log.clear()
            await store.refresh()

            #expect(health.log.all == Self.signalReads)
            #expect(store.lastOuting?.id == run.id)
        }
    }

    @Test("A session deleted or merged reads everything again through the pass")
    func sessionChangeGoesThroughThePass() async throws {
        let health = SinglePassHealth()
        let old = Self.session(startedAt: referenceNoon.addingTimeInterval(-5 * 86_400))
        health.workouts.set([old])
        try await withHealth(health) {
            let recap = RecapStore()
            let store = try StreakTestSupport.everyDayStore(recap: recap)
            await store.refresh()
            #expect(store.lastOuting?.id == old.id)

            health.workouts.set([])
            health.log.clear()
            await recap.sessionsChanged()

            #expect(health.log.all == Self.wholeReads)
            #expect(store.lastOuting == nil)
        }
    }

    @Test("A signal that overtakes a whole read of the sessions reads them whole too")
    func signalDoesNotDropAWholeRead() async throws {
        let health = SinglePassHealth()
        let old = Self.session(startedAt: referenceNoon.addingTimeInterval(-5 * 86_400))
        health.workouts.set([old])
        // The whole read of the sessions waits while `isHeld`.
        let isHeld = LockedRef(false)
        let isWaiting = LockedRef(false)
        let (gate, release) = AsyncStream<Void>.makeStream()
        let sessions = health.sessions
        try await withDependencies {
            $0.date = .constant(referenceNoon)
            $0.healthMetrics = health.metrics
            $0.healthWorkouts = sessions
            $0.healthWorkouts.recentWorkouts = { daysBack in
                if isHeld.value, daysBack > HistoryPatch.days {
                    isHeld.set(false)
                    isWaiting.set(true)
                    for await _ in gate {}
                }
                return try await sessions.recentWorkouts(daysBack)
            }
        } operation: {
            let recap = RecapStore()
            let store = try StreakTestSupport.everyDayStore(recap: recap)
            await store.refresh()
            #expect(store.lastOuting?.id == old.id)

            // Deleted in the Bilan, five days back; Santé signals meanwhile.
            health.workouts.set([])
            isHeld.set(true)
            let deletion = Task { await recap.sessionsChanged() }
            await waitUntil { isWaiting.value }
            await store.refresh()
            release.finish()
            await deletion.value

            #expect(store.lastOuting == nil)
            // Paid once: the next signal reads two days.
            health.log.clear()
            await store.refresh()
            #expect(health.log.all == Self.signalReads)
        }
    }

    @Test("A session its detail waits for is looked for in the last two days")
    func awaitedSessionReadsTwoDays() async throws {
        let health = SinglePassHealth()
        try await withHealth(health) {
            let recap = RecapStore()
            let store = try StreakTestSupport.everyDayStore(recap: recap)
            await store.refresh()

            let run = Self.session(startedAt: referenceNoon.addingTimeInterval(-3_600))
            health.workouts.set([run])
            health.log.clear()
            await recap.reload(everything: false)

            #expect(health.log.all == Self.signalReads)
            #expect(store.lastOuting?.id == run.id)
        }
    }

    @Test("At midnight the home reads the new day, at once or when it is seen again")
    func dayChangeReadsTheNewDay() async throws {
        let health = SinglePassHealth()
        let now = LockedRef(referenceNoon)
        try await withHealth(health, now: now) {
            let store = try StreakTestSupport.everyDayStore(recap: RecapStore())
            await store.refresh()

            now.set(Calendar.current.startOfDay(1, daysFrom: referenceNoon))
            health.log.clear()
            await store.somethingChanged()
            #expect(health.log.all == Self.wholeReads)
            #expect(store.snapshot?.date == now.value)

            now.set(Calendar.current.startOfDay(2, daysFrom: referenceNoon))
            await store.setObservationPaused(true)
            health.log.clear()
            await store.somethingChanged()
            #expect(health.log.all.isEmpty)
            await store.setObservationPaused(false)
            #expect(store.snapshot?.date == now.value)
        }
    }

    @Test("A new goal measures the week again without reading")
    func goalChangeReadsNothing() async throws {
        let health = SinglePassHealth()
        let suiteName = "TodayStoreSinglePassTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let preferences = UserPreferences(defaults: defaults)
        preferences.activeDays = Set(Weekday.allCases)
        preferences.minutesGoal = 20
        try await withHealth(health) {
            let store = TodayStore(recap: RecapStore())
            store.apply(preferences: preferences)
            await store.refresh()
            let met = try #require(store.week?.goalDaysMet)
            #expect(met > 0)

            health.log.clear()
            preferences.minutesGoal = 60
            store.apply(preferences: preferences)

            #expect(store.week?.goalDaysMet == 0)
            #expect(health.log.all.isEmpty)
        }
    }
}

/// The forecast is read beside the pass, never inside it (#1583).
@Suite("TodayStore detached weather")
struct TodayStoreDetachedWeatherTests {
    /// A forecast that waits for `release`, and counts how often it is asked.
    private static func gatedWeather(_ asked: LockedRef<Int>) -> (client: WeatherClient, release: @Sendable () -> Void) {
        let (gate, continuation) = AsyncStream<Void>.makeStream()
        let client = WeatherClient(forecast: { _, _ in
            asked.set(asked.value + 1)
            for await _ in gate { break }
            return WeatherSnapshot(temperatureCelsius: 18, condition: "Ensoleillé", advice: "idéal")
        })
        return (client, { continuation.finish() })
    }

    @Test("Two passes that overlap share one forecast request")
    func overlappingPassesShareTheForecast() async {
        let asked = LockedRef(0)
        let weather = Self.gatedWeather(asked)
        await withDependencies {
            $0.date = .constant(referenceNoon)
            $0.healthMetrics = SinglePassHealth().metrics
            $0.location = .previewValue
            $0.weather = weather.client
        } operation: {
            let store = TodayStore(recap: RecapStore())
            await store.refresh()
            await waitUntil { asked.value == 1 }
            // The second pass starts while the first one's forecast is awaited.
            await store.refresh()
            #expect(store.snapshot?.weather.isAvailable == false)

            weather.release()
            await store.weatherRead?.value
            #expect(asked.value == 1)
            #expect(store.snapshot?.weather.temperatureCelsius == 18)

            // A later pass keeps the forecast while it asks for a new one.
            await store.refresh()
            #expect(store.snapshot?.weather.temperatureCelsius == 18)
            await store.weatherRead?.value
            #expect(asked.value == 2)
        }
    }

    @Test("The Santé observer starts while the forecast is still awaited")
    func observerDoesNotWaitForTheForecast() async {
        let asked = LockedRef(0)
        let weather = Self.gatedWeather(asked)
        await withDependencies {
            $0.date = .constant(referenceNoon)
            $0.healthMetrics = SinglePassHealth().metrics
            $0.location = .previewValue
            $0.weather = weather.client
        } operation: {
            let store = TodayStore(recap: RecapStore())
            await store.bootstrap()

            #expect(store.observerTask != nil)
            #expect(store.snapshot?.steps == 4_000)
            #expect(store.snapshot?.weather.isAvailable == false)

            store.observerTask?.cancel()
            weather.release()
            await store.weatherRead?.value
        }
    }
}
