import CoreLocation
import FouleeDomain
import Foundation
import Testing
@testable import FouleeWatch

/// A ride pauses at a stop and resumes on the move (#843), through the same
/// pause as the button.
@Suite("Watch auto-pause")
struct WatchAutoPauseTests {
    private func fix(speed: Double, at date: Date) -> CLLocation {
        CLLocation(
            coordinate: CLLocationCoordinate2D(latitude: 44.84, longitude: -0.58),
            altitude: 10, horizontalAccuracy: 5, verticalAccuracy: 5,
            course: 0, speed: speed, timestamp: date
        )
    }

    private func ride(autoPause: Bool = true) async -> (WorkoutHealthKitStub, WatchWorkoutStore) {
        let stub = WorkoutHealthKitStub()
        let store = stub.makeStore()
        store.pausesRidesAtStops = { autoPause }
        await store.start(activity: .cycling)
        return (stub, store)
    }

    @Test("A stop pauses the ride, and riding again resumes it")
    func stopAndGo() async {
        let (stub, store) = await ride()
        let clock = stub.clock

        clock.advance(by: 10)
        store.hear(fix(speed: 6, at: clock.now))
        clock.advance(by: AutoPauseRule.stopDelay)
        store.checkAutoPause(at: clock.now)
        #expect(store.isPaused)
        #expect(stub.pauseCalls == 1)

        clock.advance(by: 20)
        store.hear(fix(speed: 4, at: clock.now))
        clock.advance(by: 2)
        store.hear(fix(speed: 4, at: clock.now))
        #expect(!store.isPaused)
        #expect(stub.resumeCalls == 1)
    }

    @Test("A slow climb is not paused, and resumes after a breather")
    func slowClimb() async {
        let (stub, store) = await ride()
        let clock = stub.clock

        // 4 km/h: a fix every 7,2 s (one every eight metres), a tick a second.
        for _ in 0..<10 {
            for _ in 0..<7 {
                clock.advance(by: 1)
                store.checkAutoPause(at: clock.now)
            }
            clock.advance(by: 0.2)
            store.hear(fix(speed: 4 / 3.6, at: clock.now))
        }
        #expect(!store.isPaused)
        #expect(stub.pauseCalls == 0)

        clock.advance(by: AutoPauseRule.stopDelay)
        store.checkAutoPause(at: clock.now)
        #expect(store.isPaused)

        for _ in 0..<2 {
            clock.advance(by: 7.2)
            store.hear(fix(speed: 4 / 3.6, at: clock.now))
        }
        #expect(!store.isPaused)
        #expect(stub.resumeCalls == 1)
    }

    @Test("A pause by hand is not undone by riding off")
    func manualPauseHolds() async {
        let (stub, store) = await ride()
        let clock = stub.clock

        store.pause()
        for _ in 0..<3 {
            clock.advance(by: 2)
            store.hear(fix(speed: 6, at: clock.now))
        }
        #expect(store.isPaused)
        #expect(stub.resumeCalls == 0)
    }

    @Test("A ride resumed by hand is not paused while its GPS comes back")
    func manualResumeWaitsForTheGPS() async {
        let (stub, store) = await ride()
        let clock = stub.clock
        clock.advance(by: 10)
        store.hear(fix(speed: 6, at: clock.now))
        store.pause()
        clock.advance(by: 60)
        store.resume()

        // Riding off at once; the GPS, lowered for the pause, takes forty
        // seconds to give a fix again.
        for _ in 0..<40 {
            clock.advance(by: 1)
            store.checkAutoPause(at: clock.now)
        }
        #expect(!store.isPaused)

        store.hear(fix(speed: 6, at: clock.now))
        clock.advance(by: AutoPauseRule.stopDelay)
        store.checkAutoPause(at: clock.now)
        #expect(store.isPaused, "a stop still pauses, counted from the first fix")
    }

    /// Ten minutes into a ride, or into a triathlon's bike stage (#1773).
    @Test(
        "A ride picked up after a relaunch is not paused before its first fix",
        arguments: [(SessionActivity.cycling, 0), (.triathlon, 3)]
    )
    func recoveredRideWaitsForTheGPS(activity: SessionActivity, activitiesBegun: Int) async {
        let stub = WorkoutHealthKitStub()
        let clock = stub.clock
        let start = clock.now
        clock.advance(by: 600)
        stub.recoverable = RecoverableSession(
            activity: activity, startedAt: start, elapsed: 600, activitiesBegun: activitiesBegun
        )
        let store = stub.makeStore()
        store.pausesRidesAtStops = { true }
        await store.recover()

        for _ in 0..<40 {
            store.checkAutoPause(at: clock.now)
            clock.advance(by: 1)
        }
        #expect(!store.isPaused)
        #expect(stub.pauseCalls == 0)

        store.hear(fix(speed: 6, at: clock.now))
        clock.advance(by: AutoPauseRule.stopDelay)
        store.checkAutoPause(at: clock.now)
        #expect(store.isPaused, "a stop still pauses, counted from the first fix")
    }

    @Test("A ride paused when the app died stays paused, and riding off resumes it")
    func recoveredPauseHolds() async {
        let stub = WorkoutHealthKitStub()
        let clock = stub.clock
        let start = clock.now
        clock.advance(by: 600)
        stub.recoverable = RecoverableSession(activity: .cycling, startedAt: start, elapsed: 300, isPaused: true)
        let store = stub.makeStore()
        store.pausesRidesAtStops = { true }
        await store.recover()

        store.checkAutoPause(at: clock.now)
        #expect(store.isPaused)
        for _ in 0..<2 {
            clock.advance(by: 2)
            store.hear(fix(speed: 6, at: clock.now))
        }
        #expect(!store.isPaused)
    }

    @Test("With the switch off, a ride never pauses itself")
    func switchOff() async {
        let (stub, store) = await ride(autoPause: false)
        stub.clock.advance(by: 60)
        store.checkAutoPause(at: stub.clock.now)
        #expect(!store.isPaused)
    }

    @Test("A walk never pauses itself")
    func walkNeverPauses() async {
        let stub = WorkoutHealthKitStub()
        let store = stub.makeStore()
        store.pausesRidesAtStops = { true }
        await store.start(activity: .walking)
        stub.clock.advance(by: 60)
        store.checkAutoPause(at: stub.clock.now)
        #expect(!store.isPaused)
    }
}
