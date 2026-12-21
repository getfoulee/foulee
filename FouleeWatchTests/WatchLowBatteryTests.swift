import FouleeDomain
import Foundation
import Testing
@testable import FouleeWatch

/// An outing on the wrist ends itself before the battery does (issue #614):
/// a watch that switches off finishes nothing, and the outing is lost to Santé.
@Suite("Watch low battery")
struct WatchLowBatteryTests {
    private func savedFlag(_ store: WatchWorkoutStore) -> Bool? {
        guard case .ended(_, let saveFailed) = store.state else { return nil }
        return saveFailed
    }

    @Test("A critical battery ends the outing and saves it to Santé")
    func criticalBatteryEndsAndSaves() async throws {
        let stub = WorkoutHealthKitStub()
        let store = stub.makeStore()
        await store.start(activity: .walking)
        stub.battery = BatteryReading(level: 0.04, isCharging: false)
        await store.endIfBatteryCritical()
        let saveFailed = try #require(savedFlag(store) as Bool?)
        #expect(!saveFailed)
        #expect(store.endedOnLowBattery)
        #expect(stub.endCollectionCalls == 1)
        #expect(stub.finishCalls == 1)
        #expect(stub.sentSnapshots.last?.isEnded == true)
    }

    @Test("A healthy battery lets the outing run")
    func healthyBatteryKeepsRunning() async {
        let stub = WorkoutHealthKitStub()
        let store = stub.makeStore()
        await store.start(activity: .walking)
        await store.endIfBatteryCritical()
        #expect(savedFlag(store) == nil)
        #expect(!store.endedOnLowBattery)
        #expect(stub.finishCalls == 0)
    }

    @Test("At 10 % the outing warns, and keeps running (#1332)")
    func lowBatteryWarnsOnce() async {
        let stub = WorkoutHealthKitStub()
        let store = stub.makeStore()
        await store.start(activity: .walking)
        await store.checkBattery()
        #expect(store.notice == nil)

        stub.battery = BatteryReading(level: 0.09, isCharging: false)
        await store.checkBattery()
        #expect(store.notice == .lowBattery(isOuting: true))
        #expect(savedFlag(store) == nil)
        #expect(stub.finishCalls == 0)
    }

    @Test("A strength session's warning says « séance », and a critical battery ends without one")
    func lowBatteryWordAndCritical() async {
        let stub = WorkoutHealthKitStub()
        let store = stub.makeStore()
        await store.start(activity: .strength)
        stub.battery = BatteryReading(level: 0.08, isCharging: false)
        store.warnIfBatteryLow()
        #expect(store.notice == .lowBattery(isOuting: false))

        let other = WorkoutHealthKitStub()
        let critical = other.makeStore()
        await critical.start(activity: .walking)
        other.battery = BatteryReading(level: 0.04, isCharging: false)
        await critical.checkBattery()
        #expect(critical.endedOnLowBattery)
        #expect(critical.notice == nil)
    }

    @Test("A watch on its charger keeps recording, however low it reads")
    func chargingKeepsRunning() async {
        let stub = WorkoutHealthKitStub()
        let store = stub.makeStore()
        await store.start(activity: .walking)
        stub.battery = BatteryReading(level: 0.02, isCharging: true)
        await store.endIfBatteryCritical()
        #expect(savedFlag(store) == nil)
        #expect(stub.finishCalls == 0)
    }

    @Test("A paused outing is ended and saved too")
    func pausedOutingEnds() async {
        let stub = WorkoutHealthKitStub()
        let store = stub.makeStore()
        await store.start(activity: .walking)
        store.pause()
        stub.battery = BatteryReading(level: 0.03, isCharging: false)
        await store.endIfBatteryCritical()
        #expect(savedFlag(store) == false)
        #expect(stub.finishCalls == 1)
    }

    @Test("Nothing to end when no outing is running")
    func idleDoesNothing() async {
        let stub = WorkoutHealthKitStub()
        stub.battery = BatteryReading(level: 0.01, isCharging: false)
        let store = stub.makeStore()
        await store.endIfBatteryCritical()
        #expect(store.state == .idle)
        #expect(!store.endedOnLowBattery)
    }

    @Test("A new outing forgets that the last one ran out of battery")
    func resetClearsTheReason() async {
        let stub = WorkoutHealthKitStub()
        let store = stub.makeStore()
        await store.start(activity: .walking)
        stub.battery = BatteryReading(level: 0.04, isCharging: false)
        await store.endIfBatteryCritical()
        store.reset()
        #expect(!store.endedOnLowBattery)
    }

    @Test("The summary says why the outing stopped, unless the save failed")
    func summaryReason() {
        let lowBattery = WatchFinishedView(
            metrics: .zero, saveFailed: false, endedOnLowBattery: true, onRetry: {}, onDone: {}
        )
        #expect(lowBattery.reasonText != nil)
        let failure = FailureNotice(.save, cause: .other, detail: "boom")
        let failed = WatchFinishedView(
            metrics: .zero, saveFailed: true, failure: failure, endedOnLowBattery: true, onRetry: {}, onDone: {}
        )
        // What to do, never HealthKit's sentence alone (#1301).
        #expect(failed.reasonText == failure.remedyText)
        let ordinary = WatchFinishedView(metrics: .zero, saveFailed: false, onRetry: {}, onDone: {})
        #expect(ordinary.reasonText == nil)
    }

    @Test("A strength session stopped by the battery says « séance » (#1023)")
    func strengthWord() {
        var metrics = WatchWorkoutMetrics.zero
        metrics.activity = .strength
        let view = WatchFinishedView(metrics: metrics, saveFailed: false, endedOnLowBattery: true, onRetry: {}, onDone: {})
        #expect(view.reasonText?.contains("séance") == true)
        #expect(view.reasonText?.contains("sortie") == false)
    }
}
