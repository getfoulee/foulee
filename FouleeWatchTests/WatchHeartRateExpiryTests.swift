import FouleeDomain
import Foundation
import Testing
@testable import FouleeWatch

/// A sensor that left the skin: its last reading leaves the screen.
@Suite("Watch heart-rate expiry")
struct WatchHeartRateExpiryTests {
    @Test("The last reading is shown while it is fresh, then nothing, and no zone")
    func staleReadingLeavesTheScreen() async throws {
        let stub = WorkoutHealthKitStub()
        let store = stub.makeStore()
        await store.start(activity: .running)
        let clock = stub.clock
        store.lastHeartRate = HeartRateReading(date: clock.now, bpm: 148)
        let zone = LiveHeartRateZone(builder: ObjectIdentifier(stub), number: 3, bands: [])

        var metrics = try #require(store.state.activeMetrics)
        clock.advance(by: HeartRateReading.maximumAge)
        store.applyHeartRate(to: &metrics, zone: zone, at: clock.now)
        #expect(metrics.heartRate == 148)
        #expect(metrics.heartRateZone == 3)
        #expect(metrics.heartRateTrace.map(\.bpm) == [148])

        clock.advance(by: 10)
        store.applyHeartRate(to: &metrics, zone: zone, at: clock.now)
        #expect(metrics.heartRate == nil)
        #expect(metrics.heartRateZone == nil)
        // The curve gets no point from a reading that old.
        #expect(metrics.heartRateTrace.map(\.bpm) == [148])
    }

    @Test("A refresh between two batches takes a stale reading off too")
    func refreshExpires() async throws {
        let stub = WorkoutHealthKitStub()
        let store = stub.makeStore()
        await store.start(activity: .running)
        let clock = stub.clock
        store.lastHeartRate = HeartRateReading(date: clock.now, bpm: 148)
        var metrics = try #require(store.state.activeMetrics)
        metrics.heartRate = 148
        metrics.heartRateZone = 3

        clock.advance(by: 20)
        store.expireHeartRate(in: &metrics, at: clock.now)
        #expect(metrics.heartRate == 148)

        clock.advance(by: 20)
        store.expireHeartRate(in: &metrics, at: clock.now)
        #expect(metrics.heartRate == nil)
        #expect(metrics.heartRateZone == nil)
    }

    @Test("A new outing starts without the last one's reading")
    func newOutingForgets() async {
        let stub = WorkoutHealthKitStub()
        let store = stub.makeStore()
        await store.start(activity: .running)
        store.lastHeartRate = HeartRateReading(date: stub.clock.now, bpm: 148)
        await store.stop()
        store.reset()

        await store.start(activity: .running)

        #expect(store.lastHeartRate == nil)
    }
}
