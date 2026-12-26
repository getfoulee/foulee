import FouleeDomain
import Foundation
import Testing
@testable import FouleeWatch

@Suite("WatchTodayStore")
struct WatchTodayStoreTests {
    @Test("Init starts with no hydration error and no denial")
    func initIsInert() throws {
        let store = try WatchTodayStore.isolated()
        #expect(store.hydrationError == nil)
        #expect(!store.waterDenied)
    }

    @Test("A failed save signalled by the notification action reaches the card")
    func failureSignalSetsHydrationError() async throws {
        let center = NotificationCenter()
        let store = try WatchTodayStore.isolated(notifications: center)
        center.post(name: .watchHydrationActionFailed, object: nil)
        await waitUntil { store.hydrationError != nil }
        #expect(store.hydrationError == "Verre non enregistré — réessaie")
    }

    @Test("A denial signalled by the notification action reaches the card")
    func denialSignalSetsWaterDenied() async throws {
        let center = NotificationCenter()
        let store = try WatchTodayStore.isolated(notifications: center)
        center.post(name: .watchHydrationActionDenied, object: nil)
        await waitUntil { store.waterDenied }
        #expect(store.waterDenied)
    }

    // MARK: - Through the HealthKit facade (#789)

    @Test("Load reads today's figures from Santé")
    func loadReadsTodaysFigures() async throws {
        let fake = FakeWatchDayHealth()
        fake.sums = [.steps: 8_421, .minutes: 34, .distance: 6.2, .calories: 412]
        fake.water = 750
        let store = try WatchTodayStore.isolated(health: fake.health)

        await store.load()

        #expect(fake.accessRequests == 1)
        #expect(store.steps == 8_421)
        #expect(store.minutes == 34)
        #expect(store.distanceKm == 6.2)
        #expect(store.calories == 412)
        #expect(store.waterML == 750)
        #expect(store.hasHealthFigures)
        #expect(!store.isLoading)
    }

    @Test("A read Santé refuses keeps the figure already on screen")
    func refusedReadKeepsTheFigure() async throws {
        let fake = FakeWatchDayHealth()
        fake.sums = [.steps: 5_000, .minutes: 20, .distance: 3.5, .calories: 200]
        fake.water = 500
        let store = try WatchTodayStore.isolated(health: fake.health)
        await store.load()

        fake.sums = [.minutes: 25]
        fake.water = nil
        await store.load()

        #expect(store.steps == 5_000)
        #expect(store.minutes == 25)
        #expect(store.distanceKm == 3.5)
        #expect(store.waterML == 500)
    }

    @Test("Without Santé, load asks nothing and draws no figures")
    func unavailableHealthAsksNothing() async throws {
        let fake = FakeWatchDayHealth()
        fake.isAvailable = false
        let store = try WatchTodayStore.isolated(health: fake.health)

        await store.load()
        await store.logGlass()

        #expect(fake.accessRequests == 0)
        #expect(fake.sumReads.isEmpty)
        #expect(fake.loggedGlasses.isEmpty)
        #expect(!store.hasHealthFigures)
    }

    @Test("A refused water write shows on the card after a load")
    func writeDenialReachesTheCard() async throws {
        let fake = FakeWatchDayHealth()
        fake.writeDenied = true
        let store = try WatchTodayStore.isolated(health: fake.health)

        await store.load()

        #expect(store.waterDenied)
    }

    @Test("A logged glass writes the synced glass size and re-reads only the water")
    func loggedGlassRereadsWater() async throws {
        let fake = FakeWatchDayHealth()
        fake.water = 1_000
        let store = try WatchTodayStore.isolated(health: fake.health)

        await store.logGlass()

        #expect(fake.loggedGlasses == [store.hydrationGlassML])
        #expect(fake.waterReads == 1)
        #expect(fake.sumReads.isEmpty)
        #expect(store.waterML == 1_000)
        #expect(store.hydrationError == nil)
        #expect(!store.waterDenied)
    }

    @Test("A glass Santé refuses says so on the card")
    func deniedGlassSetsWaterDenied() async throws {
        let fake = FakeWatchDayHealth()
        fake.logOutcome = .denied
        let store = try WatchTodayStore.isolated(health: fake.health)

        await store.logGlass()

        #expect(store.waterDenied)
        #expect(fake.waterReads == 0)
    }

    @Test("A glass that fails to save shows the error, and the next one clears it")
    func failedGlassThenSuccess() async throws {
        let fake = FakeWatchDayHealth()
        fake.logOutcome = .failed
        let store = try WatchTodayStore.isolated(health: fake.health)

        await store.logGlass()
        #expect(store.hydrationError == "Verre non enregistré — réessaie")

        fake.logOutcome = .logged(milliliters: store.hydrationGlassML)
        await store.logGlass()
        #expect(store.hydrationError == nil)
    }

    @Test("The session's day page reads steps and minutes only, without asking for access")
    func sessionRefreshReadsTwoSums() async throws {
        let fake = FakeWatchDayHealth()
        fake.sums = [.steps: 3_000, .minutes: 12, .distance: 2]
        let store = try WatchTodayStore.isolated(health: fake.health)

        await store.refreshForSession()

        #expect(fake.accessRequests == 0)
        #expect(Set(fake.sumReads) == [.steps, .minutes])
        #expect(fake.waterReads == 0)
        #expect(store.steps == 3_000)
        #expect(store.minutes == 12)
        #expect(store.distanceKm == 0)
    }

    @Test("The observer's call as it registers, during the first load, reads nothing twice")
    func registrationCallIsDropped() async throws {
        let fake = FakeWatchDayHealth()
        fake.water = 500
        let store = try WatchTodayStore.isolated(health: fake.health)
        store.startObserving()
        // HealthKit calls a new observer once, before any change.
        fake.duringLoad = { fake.waterChanged() }

        await store.load()
        for _ in 0..<20 { await Task.yield() }

        #expect(fake.accessRequests == 1)
        #expect(fake.sumReads.count == 4)
        #expect(fake.waterReads == 1)
        #expect(store.hasHealthFigures)
    }

    @Test("Water that changes during a load is read again once, and the load's figures are kept")
    func changeDuringLoadIsReadAfterIt() async throws {
        let fake = FakeWatchDayHealth()
        fake.sums = [.steps: 4_000]
        fake.water = 500
        let store = try WatchTodayStore.isolated(health: fake.health)
        store.startObserving()
        fake.waterChanged()
        await waitUntil { store.waterML == 500 }
        let readsBefore = fake.waterReads

        fake.duringLoad = { fake.waterChanged() }
        await store.load()

        #expect(fake.waterReads == readsBefore + 2)
        #expect(fake.accessRequests == 1)
        #expect(store.steps == 4_000)
        #expect(store.hasHealthFigures)
    }

    @Test("Water that changes outside a load costs one read, not the whole day")
    func changeOutsideLoadReadsOnlyWater() async throws {
        let fake = FakeWatchDayHealth()
        let store = try WatchTodayStore.isolated(health: fake.health)
        store.startObserving()

        fake.water = 750
        fake.waterChanged()
        await waitUntil { store.waterML == 750 }

        #expect(fake.sumReads.isEmpty)
        #expect(fake.accessRequests == 0)
    }

    @Test("Back in front, the day is read again, unless a load is already reading it")
    func reloadsOnActivation() async throws {
        let fake = FakeWatchDayHealth()
        fake.sums = [.steps: 1_000]
        let store = try WatchTodayStore.isolated(health: fake.health)
        await store.load()

        fake.sums = [.steps: 9_000]
        await store.reloadIfIdle()
        #expect(store.steps == 9_000)
        #expect(fake.accessRequests == 2)

        // The scene turns active while the first load of a launch runs.
        fake.duringLoad = { Task { @MainActor in await store.reloadIfIdle() } }
        await store.load()
        #expect(fake.accessRequests == 3)
    }

    @Test("A wrist raised again within the minute reads nothing; a minute later, or on another day, the day is read")
    func wristRaisesAreSpaced() async throws {
        let fake = FakeWatchDayHealth()
        fake.sums = [.steps: 1_000, .minutes: 10, .distance: 1, .calories: 50]
        let clock = ManualClock()
        let store = try WatchTodayStore.isolated(health: fake.health, clock: clock)
        await store.load()
        try #require(fake.sumReads.count == 4)

        fake.sums[.steps] = 1_040
        for _ in 0..<5 {
            clock.advance(by: 10)
            await store.reloadIfIdle()
        }
        #expect(fake.sumReads.count == 4, "five raises in fifty seconds ask Santé nothing")
        #expect(fake.accessRequests == 1)
        #expect(store.steps == 1_000)

        clock.advance(by: 10)
        await store.reloadIfIdle()
        #expect(fake.sumReads.count == 8)
        #expect(store.steps == 1_040)

        // The next day, however soon after the last read.
        let midnight = try #require(Calendar.current.nextDate(
            after: clock.now, matching: DateComponents(hour: 0), matchingPolicy: .nextTime
        ))
        clock.advance(by: midnight.timeIntervalSince(clock.now) - 5)
        await store.reloadIfIdle()
        try #require(fake.sumReads.count == 12)
        clock.advance(by: 10)
        await store.reloadIfIdle()
        #expect(fake.sumReads.count == 16, "the day changed")
    }

    @Test("A read Santé refused is tried again at the next raise, not a minute later")
    func refusedReadIsNotFresh() async throws {
        let fake = FakeWatchDayHealth()
        let store = try WatchTodayStore.isolated(health: fake.health)
        await store.load()
        try #require(store.steps == 0)

        fake.sums = [.steps: 9_000, .minutes: 10, .distance: 1, .calories: 50]
        await store.reloadIfIdle()
        #expect(store.steps == 9_000)
    }

    @Test("The water observer is registered once and reloads the day when Santé changes")
    func waterObserverReloads() async throws {
        let fake = FakeWatchDayHealth()
        let store = try WatchTodayStore.isolated(health: fake.health)

        store.startObserving()
        store.startObserving()
        try #require(fake.observers.count == 1)

        fake.water = 1_250
        fake.waterChanged()
        await waitUntil { store.waterML == 1_250 }
        #expect(store.waterML == 1_250)
    }
}
