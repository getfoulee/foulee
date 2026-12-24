import Dependencies
import FouleeDomain
import Foundation
import Testing
@testable import Foulee

/// What the Bilan and the home keep in step (#1593): a session changed
/// through one store, a read overtaken by another, a read that fails, and the
/// page turned to.
@Suite("Recap store, sessions and reads")
struct RecapStoreSessionsTests {
    private let calendar = Calendar.iso8601Monday
    nonisolated private struct Denied: Error {}

    private var saturday: Date {
        calendar.date(from: DateComponents(year: 2026, month: 10, day: 10, hour: 12))!
    }

    private var walk: WorkoutSummary {
        let thursday = calendar.date(from: DateComponents(year: 2026, month: 10, day: 8, hour: 12))!
        return WorkoutSummary(
            id: UUID(),
            startedAt: thursday,
            endedAt: thursday.addingTimeInterval(1_800),
            durationSeconds: 1_800,
            distanceKm: 2.4,
            activeCalories: 120,
            sourceName: "Foulée",
            activity: .walking
        )
    }

    @Test("A session deleted through the Bilan leaves the home too, and the other way round")
    func deletionReachesTheOtherStore() async {
        let inSante = LockedRef([walk])
        await withDependencies {
            $0.date = .constant(saturday)
            $0.healthWorkouts.recentWorkouts = { _ in inSante.value }
        } operation: {
            let home = RecapStore()
            let bilan = RecapStore(sharingSessionsWith: home)
            await home.load(goalMinutes: 20, activeDays: Set(Weekday.allCases))
            await bilan.load(goalMinutes: 20, activeDays: Set(Weekday.allCases), withHistory: true)
            #expect(home.lastOuting != nil)

            inSante.set([])
            await bilan.sessionsChanged()
            #expect(bilan.recaps[.week]?.totals.outings == 0)
            #expect(home.lastOuting == nil)
            #expect(home.monthWorkouts.isEmpty)

            inSante.set([walk])
            await home.sessionsChanged()
            #expect(home.lastOuting != nil)
            #expect(bilan.recaps[.week]?.totals.outings == 1)
            // Each store reads again what it was asked for: the Bilan its history.
            #expect(bilan.streak != nil)
            #expect(home.streak == nil)
        }
    }

    @Test("A merge through one store is read by the other")
    func mergeReachesTheOtherStore() async throws {
        let first = walk
        var second = walk
        second.id = UUID()
        second.startedAt = first.startedAt.addingTimeInterval(2_400)
        second.endedAt = first.startedAt.addingTimeInterval(4_200)
        let parts = [first, second]
        let stored = LockedRef<[OutingMerge]>([])
        await withDependencies {
            $0.date = .constant(saturday)
            $0.outingMerges = OutingMergeClient(read: { stored.value }, write: { stored.set($0) })
            $0.healthWorkouts.recentWorkouts = { _ in OutingMerges.applying(stored.value, to: parts) }
        } operation: {
            let home = RecapStore()
            let bilan = RecapStore(sharingSessionsWith: home)
            await home.load(goalMinutes: 20, activeDays: Set(Weekday.allCases))
            await bilan.load(goalMinutes: 20, activeDays: Set(Weekday.allCases))
            #expect(home.monthWorkouts.count == 2)

            await bilan.merge(parts[0], with: parts[1])
            #expect(bilan.recaps[.week]?.totals.outings == 1)
            #expect(home.monthWorkouts.count == 1)
            #expect(home.lastOuting?.legs.count == 2)
        }
    }

    /// The read that began before a change comes back after the one that
    /// followed it: its older sessions must not replace the newer ones.
    @Test("A read overtaken by a later one is dropped")
    func overtakenReadIsDropped() async {
        let session = walk
        let calls = LockedRef(0)
        let (entered, enter) = AsyncStream<Void>.makeStream()
        let (gate, release) = AsyncStream<Void>.makeStream()
        await withDependencies {
            $0.date = .constant(saturday)
            $0.healthWorkouts.recentWorkouts = { _ in
                calls.set(calls.value + 1)
                guard calls.value == 1 else { return [session] }
                enter.yield()
                for await _ in gate { break }
                return []
            }
        } operation: {
            let store = RecapStore()
            let older = Task { await store.load(goalMinutes: 20, activeDays: Set(Weekday.allCases)) }
            for await _ in entered { break }

            await store.load(goalMinutes: 20, activeDays: Set(Weekday.allCases))
            #expect(store.recaps[.week]?.totals.outings == 1)
            #expect(!store.isLoading)

            release.yield()
            await older.value
            #expect(store.recaps[.week]?.totals.outings == 1)
            #expect(store.lastOuting == session)
            #expect(!store.isLoading)
        }
    }

    @Test("A refresh that fails keeps the last figures and says so, until a read works")
    func failedRefresh() async {
        let today = calendar.startOfDay(for: saturday)
        let fails = LockedRef(false)
        await withDependencies {
            $0.date = .constant(saturday)
            $0.healthMetrics.dailyMinutes = { _ in
                if fails.value { throw Denied() }
                return [DailyMinutes(date: today, minutes: 30)]
            }
        } operation: {
            let store = RecapStore()
            await store.load(goalMinutes: 20, activeDays: Set(Weekday.allCases), withHistory: true)
            #expect(store.lastError == nil)

            fails.set(true)
            await store.reload()
            #expect(store.lastError != nil)
            #expect(store.recaps[.week]?.totals.minutes == 30)
            #expect(store.streak?.current == 1)
            #expect(!store.isLoading)

            fails.set(false)
            await store.reload()
            #expect(store.lastError == nil)
        }
    }

    /// The screen draws the streak's outline only while a read may still
    /// bring it: a first read that failed ends with no streak, an error, and
    /// nothing loading.
    @Test("A first read that fails ends with an error and no streak to wait for")
    func failedFirstRead() async {
        await withDependencies {
            $0.date = .constant(saturday)
            $0.healthMetrics.dailyMinutes = { _ in throw Denied() }
        } operation: {
            let store = RecapStore()
            await store.load(goalMinutes: 20, activeDays: Set(Weekday.allCases), withHistory: true)
            #expect(store.streak == nil)
            #expect(store.lastError != nil)
            #expect(!store.isLoading)
            #expect(store.content(for: RecapPeriod.current(.week, at: saturday, calendar: calendar)) == nil)
        }
    }

    @Test("A page turned to is worked out once, and again by the next read")
    func preparedPageFollowsTheReads() async throws {
        let minutes = LockedRef(30)
        let september = RecapPeriod.monthSoFar(at: saturday, calendar: calendar).earlier(calendar: calendar)
        let day = september.start
        await withDependencies {
            $0.date = .constant(saturday)
            $0.healthMetrics.dailyMinutes = { _ in [DailyMinutes(date: day, minutes: minutes.value)] }
        } operation: {
            let store = RecapStore()
            // Asked for before any read: nothing yet, then the first read has it.
            store.prepare(september)
            #expect(store.content(for: september) == nil)
            await store.load(goalMinutes: 20, activeDays: Set(Weekday.allCases))
            #expect(store.content(for: september)?.recap.totals.minutes == 30)

            // A page never turned to is not worked out by looking it up.
            let august = september.earlier(calendar: calendar)
            #expect(store.content(for: august) == nil)

            minutes.set(45)
            await store.reload()
            #expect(store.content(for: september)?.recap.totals.minutes == 45)
        }
    }
}
