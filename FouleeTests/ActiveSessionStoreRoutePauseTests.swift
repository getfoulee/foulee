import Clocks
import Dependencies
import FouleeDomain
import Foundation
import Testing
@testable import Foulee

/// What a pause by hand does to the route (issue #1562): the GPS is let go,
/// and where the phone went meanwhile is not drawn.
@Suite("ActiveSessionStore route during a pause")
struct ActiveSessionStoreRoutePauseTests {
    private static let before = Coordinate(latitude: 48.860, longitude: 2.330)
    private static let during = Coordinate(latitude: 48.870, longitude: 2.340)
    private static let after = Coordinate(latitude: 48.861, longitude: 2.331)

    @Test("A paused outing lets the GPS go, keeps no fix, and takes both back at the resume")
    func pauseLeavesTheRouteAlone() async {
        let (fixes, feed) = AsyncStream.makeStream(of: LocationFix.self)
        let pauses = LockedRef<[Bool]>([])
        await withDependencies {
            $0.date = .constant(Date(timeIntervalSince1970: 1_700_000_000))
            $0.pedometer = .testValue
            $0.healthWorkouts = .testValue
            $0.continuousClock = TestClock()
            var location = LocationClient.testValue
            location.routeUpdates = { fixes }
            location.setRoutePaused = { pauses.set(pauses.value + [$0]) }
            $0.location = location
        } operation: {
            let store = ActiveSessionStore()
            store.start()
            feed.yield(LocationFix(Self.before))
            await waitUntil { store.route == [Self.before] }

            await store.pause()
            #expect(pauses.value == [true])
            feed.yield(LocationFix(Self.during))
            // The fix of the pause is read and dropped before the resume.
            for _ in 0..<50 { await Task.yield() }

            store.resume()
            await waitUntil { pauses.value == [true, false] }
            feed.yield(LocationFix(Self.after))
            await waitUntil { store.route.count == 2 }
            #expect(store.route == [Self.before, Self.after])
            store.reset()
        }
    }

    @Test("A sport without a route has no GPS to let go")
    func noRouteNoPause() async {
        let pauses = LockedRef<[Bool]>([])
        await withDependencies {
            $0.date = .constant(Date(timeIntervalSince1970: 1_700_000_000))
            $0.pedometer = .testValue
            $0.healthWorkouts = .testValue
            $0.continuousClock = TestClock()
            var location = LocationClient.testValue
            location.setRoutePaused = { pauses.set(pauses.value + [$0]) }
            $0.location = location
        } operation: {
            let store = ActiveSessionStore()
            store.start(activity: .yoga)
            await store.pause()
            #expect(pauses.value.isEmpty)
            store.reset()
        }
    }
}
