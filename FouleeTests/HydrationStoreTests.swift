import Dependencies
import FouleeDomain
import Foundation
import Testing
@testable import Foulee

@Suite("HydrationStore")
struct HydrationStoreTests {
    nonisolated struct Boom: Error, LocalizedError {
        var errorDescription: String? { "Santé a refusé l'écriture" }
    }

    @Test("A failed water write surfaces lastError instead of vanishing")
    func failedWriteSurfacesLastError() async {
        await withDependencies {
            var client = HealthWaterClient.testValue
            client.logWater = { _ in throw Boom() }
            $0.healthWater = client
        } operation: {
            let store = HydrationStore()
            await store.logGlass(ml: 250)

            #expect(store.lastError?.step == .logWater)
            #expect(store.lastError?.detail == "Santé a refusé l'écriture")
            #expect(store.writeDenied == false)
        }
    }

    @Test("A denied authorization blocks the save and raises writeDenied")
    func deniedAuthorizationBlocksSave() async {
        let didAttemptSave = LockedRef(false)
        await withDependencies {
            var client = HealthWaterClient.testValue
            client.waterWriteDenied = { true }
            client.logWater = { _ in didAttemptSave.set(true); return UUID() }
            $0.healthWater = client
        } operation: {
            let store = HydrationStore()
            await store.logGlass(ml: 250)

            #expect(store.writeDenied == true)
            #expect(didAttemptSave.value == false)
            #expect(store.lastError == nil)
        }
    }

    @Test("Refresh exposes the denied write status alongside the intake")
    func refreshExposesWriteDenied() async {
        await withDependencies {
            var client = HealthWaterClient.testValue
            client.waterWriteDenied = { true }
            client.todayWaterML = { 750 }
            $0.healthWater = client
            $0.date = .constant(referenceNoon)
        } operation: {
            let store = HydrationStore()
            await store.refresh()

            #expect(store.intakeML == 750)
            #expect(store.writeDenied == true)
        }
    }

    @Test("A failed read keeps the intake read earlier the same day")
    func failedReadKeepsTodaysIntake() async {
        let failing = LockedRef(false)
        await withDependencies {
            var client = HealthWaterClient.testValue
            client.todayWaterML = {
                if failing.value { throw Boom() }
                return 750
            }
            $0.healthWater = client
            $0.date = .constant(referenceNoon)
        } operation: {
            let store = HydrationStore()
            await store.refresh()
            #expect(store.intakeML == 750)

            failing.set(true)
            await store.refresh()
            #expect(store.intakeML == 750)
        }
    }

    @Test("A failed read after midnight does not show yesterday's intake")
    func failedReadDropsYesterdaysIntake() async {
        let now = LockedRef(referenceNoon)
        let failing = LockedRef(false)
        await withDependencies {
            var client = HealthWaterClient.testValue
            client.todayWaterML = {
                if failing.value { throw Boom() }
                return 750
            }
            $0.healthWater = client
            $0.date = DateGenerator { now.value }
        } operation: {
            let store = HydrationStore()
            await store.refresh()
            #expect(store.intakeML == 750)

            now.set(referenceNoon.addingTimeInterval(86_400))
            failing.set(true)
            await store.refresh()
            #expect(store.intakeML == 0)
        }
    }
}

@Suite("HydrationNotificationCenter", .serialized)
struct HydrationNotificationCenterTests {
    @Test("A denied authorization stamps 'failed' and never fakes a logged glass")
    func deniedActionStampsFailure() async throws {
        let suiteName = "HydrationNotificationCenterTests"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defaults.removePersistentDomain(forName: suiteName)
        defaults.set(200, forKey: "preferences.hydrationGlassML")
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let didAttemptSave = LockedRef(false)
        var client = HealthWaterClient.testValue
        client.waterWriteDenied = { true }
        client.logWater = { _ in didAttemptSave.set(true); return UUID() }
        let center = HydrationNotificationCenter(healthWater: client, defaults: defaults)

        // The confirmation stamp lands in the standard defaults (shared with
        // the toast) — clear it around the assertion.
        UserDefaults.standard.removeObject(forKey: HydrationNotification.confirmKey)
        defer { UserDefaults.standard.removeObject(forKey: HydrationNotification.confirmKey) }

        await center.handle(action: HydrationNotification.drankAction)

        #expect(didAttemptSave.value == false)
        let stamp = UserDefaults.standard.dictionary(forKey: HydrationNotification.confirmKey)
        #expect(stamp?["kind"] as? String == "failed")
        #expect(stamp?["amount"] as? Int == 200)
    }

    @Test("« Rappelle-moi » schedules one reminder after the snooze delay of the settings")
    func snoozeSchedulesThroughTheInjectedClient() async throws {
        let suiteName = "HydrationNotificationCenterTests"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defaults.removePersistentDomain(forName: suiteName)
        defaults.set(45, forKey: "preferences.hydrationSnoozeMinutes")
        defer { defaults.removePersistentDomain(forName: suiteName) }

        UserDefaults.standard.removeObject(forKey: HydrationNotification.confirmKey)
        defer { UserDefaults.standard.removeObject(forKey: HydrationNotification.confirmKey) }

        let scheduled = LockedRef<[TimeInterval]>([])
        await withDependencies {
            $0.notifications.scheduleHydrationSnooze = { interval in scheduled.set(scheduled.value + [interval]) }
        } operation: {
            let center = HydrationNotificationCenter(healthWater: .testValue, defaults: defaults)
            await center.handle(action: HydrationNotification.snoozeAction)
        }

        #expect(scheduled.value == [45 * 60])
        let stamp = UserDefaults.standard.dictionary(forKey: HydrationNotification.confirmKey)
        #expect(stamp?["kind"] as? String == "snooze")
        #expect(stamp?["amount"] as? Int == 45)
    }

    @Test("A throwing water write stamps 'failed' too")
    func failedWriteStampsFailure() async throws {
        nonisolated struct Boom: Error {}
        let suiteName = "HydrationNotificationCenterTests"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defaults.removePersistentDomain(forName: suiteName)
        defer { defaults.removePersistentDomain(forName: suiteName) }

        var client = HealthWaterClient.testValue
        client.logWater = { _ in throw Boom() }
        let center = HydrationNotificationCenter(healthWater: client, defaults: defaults)

        UserDefaults.standard.removeObject(forKey: HydrationNotification.confirmKey)
        defer { UserDefaults.standard.removeObject(forKey: HydrationNotification.confirmKey) }

        await center.handle(action: HydrationNotification.drankAction)

        let stamp = UserDefaults.standard.dictionary(forKey: HydrationNotification.confirmKey)
        #expect(stamp?["kind"] as? String == "failed")
        // No glass size in the defaults → the default 250 mL rides the stamp.
        #expect(stamp?["amount"] as? Int == 250)
    }
}
