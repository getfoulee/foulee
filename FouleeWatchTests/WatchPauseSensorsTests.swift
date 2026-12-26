import CoreLocation
import FouleeDomain
import FouleeHealth
import Foundation
import Testing
@testable import FouleeWatch

/// A barometer the test feeds, one stream per opening.
private final class FakeAltitude {
    private(set) var opened = 0
    private(set) var closed = 0
    private var continuation: AsyncStream<Elevation>.Continuation?

    var client: AltitudeClient {
        AltitudeClient {
            AsyncStream { continuation in
                continuation.onTermination = { _ in
                    Task { @MainActor in self.closed += 1 }
                }
                Task { @MainActor in
                    self.continuation = continuation
                    self.opened += 1
                }
            }
        }
    }

    func deliver(ascent: Double, descent: Double = 0) {
        continuation?.yield(Elevation(ascent: ascent, descent: descent))
    }
}

/// What a pause does to the GPS and the barometer: a pause by hand lowers
/// both, a ride that paused itself keeps the fixes its resume reads (#843).
@Suite("Watch sensors during a pause")
struct WatchPauseSensorsTests {
    private func fix(speed: Double, latitude: Double = 44.84, at date: Date) -> CLLocation {
        CLLocation(
            coordinate: CLLocationCoordinate2D(latitude: latitude, longitude: -0.58),
            altitude: 10, horizontalAccuracy: 5, verticalAccuracy: 5,
            course: 0, speed: speed, timestamp: date
        )
    }

    private func ride(
        gps: FakeRouteSource,
        barometer: FakeAltitude = FakeAltitude()
    ) async -> (WorkoutHealthKitStub, WatchWorkoutStore) {
        let stub = WorkoutHealthKitStub()
        let store = stub.makeStore(
            route: WatchRouteStore(source: gps.source),
            climb: WatchClimbStore(source: barometer.client)
        )
        store.pausesRidesAtStops = { true }
        await store.start(activity: .cycling)
        await waitUntil { gps.openedStreams == 1 && barometer.opened == 1 }
        return (stub, store)
    }

    @Test("A pause by hand lowers the GPS and keeps its fixes out of the route")
    func manualPauseLowersTheGPS() async {
        let gps = FakeRouteSource()
        let (stub, store) = await ride(gps: gps)
        let clock = stub.clock
        gps.deliver(fix(speed: 6, latitude: 44.840, at: clock.now))
        await waitUntil { store.route.locations.count == 1 }

        store.pause()
        #expect(gps.pauses == [true])
        clock.advance(by: 600)
        gps.deliver(fix(speed: 1, latitude: 44.841, at: clock.now))
        await drainMainActor()
        #expect(store.route.locations.count == 1)

        store.resume()
        #expect(gps.pauses == [true, false])
        gps.deliver(fix(speed: 6, latitude: 44.842, at: clock.now))
        await waitUntil { store.route.locations.count == 2 }
        #expect(store.route.locations.map(\.coordinate.latitude) == [44.840, 44.842])
    }

    @Test("A ride that paused itself keeps the GPS, and resumes from its fixes")
    func automaticPauseKeepsTheGPS() async {
        let gps = FakeRouteSource()
        let (stub, store) = await ride(gps: gps)
        let clock = stub.clock
        clock.advance(by: 10)
        gps.deliver(fix(speed: 6, at: clock.now))
        await waitUntil { store.route.locations.count == 1 }
        clock.advance(by: AutoPauseRule.stopDelay)
        store.checkAutoPause(at: clock.now)
        #expect(store.isPaused)
        #expect(gps.pauses.isEmpty)

        clock.advance(by: 20)
        gps.deliver(fix(speed: 4, at: clock.now))
        await waitUntil { store.route.locations.count == 2 }
        clock.advance(by: 2)
        gps.deliver(fix(speed: 4, at: clock.now))
        await waitUntil { store.route.locations.count == 3 }

        #expect(!store.isPaused)
        #expect(stub.resumeCalls == 1)
        #expect(gps.pauses.isEmpty)
    }

    @Test("A pause by hand over a ride's own pause lowers the GPS too")
    func manualPauseOverAnAutomaticOne() async {
        let gps = FakeRouteSource()
        let (stub, store) = await ride(gps: gps)
        stub.clock.advance(by: AutoPauseRule.stopDelay + 10)
        store.checkAutoPause(at: stub.clock.now)
        #expect(store.isPaused)

        store.pause()

        #expect(gps.pauses == [true])
    }

    @Test("An outing stopped while paused leaves the GPS as the next one needs it")
    func stopWhilePaused() async {
        let gps = FakeRouteSource()
        let (_, store) = await ride(gps: gps)
        store.pause()

        await store.stop()

        #expect(gps.pauses == [true, false])
    }

    @Test("The barometer is closed during a pause, by hand or not, and what it climbs then is not counted")
    func pauseClosesTheBarometer() async throws {
        let gps = FakeRouteSource()
        let barometer = FakeAltitude()
        let (stub, store) = await ride(gps: gps, barometer: barometer)
        let clock = stub.clock
        barometer.deliver(ascent: 40)
        await waitUntil { store.climb.trail.total.ascent == 40 }

        // By hand.
        store.pause()
        await waitUntil { barometer.closed == 1 }
        clock.advance(by: 300)
        store.resume()
        await waitUntil { barometer.opened == 2 }
        // The new opening counts from zero: its readings add to the outing's.
        clock.advance(by: 60)
        barometer.deliver(ascent: 5, descent: 2)
        await waitUntil { store.climb.trail.total == Elevation(ascent: 45, descent: 2) }

        // By the ride's own stop, which waits for the first fix after a
        // resume by hand (#1716).
        gps.deliver(fix(speed: 6, at: clock.now))
        await waitUntil { store.route.locations.count == 1 }
        clock.advance(by: AutoPauseRule.stopDelay + 10)
        store.checkAutoPause(at: clock.now)
        try #require(store.isPaused)
        await waitUntil { barometer.closed == 2 }
        #expect(barometer.opened == 2)
    }

    @Test("A sport that reads no altitude opens no barometer at the resume")
    func noBarometerWithoutAltitude() async throws {
        let barometer = FakeAltitude()
        let stub = WorkoutHealthKitStub()
        let store = stub.makeStore(climb: WatchClimbStore(source: barometer.client))
        try #require(!SessionActivity.strength.sport.descriptor.readsAltitude)
        await store.start(activity: .strength)

        store.pause()
        store.resume()
        await drainMainActor()

        #expect(barometer.opened == 0)
    }
}
