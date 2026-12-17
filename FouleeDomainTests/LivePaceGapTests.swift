@testable import FouleeDomain
import Testing

struct LivePaceGapTests {
    @Test func theFirstMinuteIsStillComputing() {
        #expect(LivePaceGap(elapsed: 59, sport: SportID.cycling.descriptor, lastFixElapsed: nil) == .computing)
        #expect(LivePaceGap(elapsed: 10, sport: SportID.walking.descriptor, lastFixElapsed: nil) == .computing)
    }

    @Test func aRideWithoutARecentFixHasAWeakGPS() {
        #expect(LivePaceGap(elapsed: 90, sport: SportID.cycling.descriptor, lastFixElapsed: nil) == .weakGPS)
        #expect(LivePaceGap(elapsed: 90, sport: SportID.cycling.descriptor, lastFixElapsed: 60) == .weakGPS)
    }

    @Test func aRideWithARecentFixIsOnlyUnknown() {
        #expect(LivePaceGap(elapsed: 90, sport: SportID.cycling.descriptor, lastFixElapsed: 80) == .unknown)
    }

    /// A walk counts its distance from the steps: the GPS is not to blame.
    @Test func aWalkNeverBlamesTheGPS() throws {
        let walking = SportID.walking.descriptor
        try #require(!walking.measuresDistanceAlongRoute)
        #expect(LivePaceGap(elapsed: 600, sport: walking, lastFixElapsed: nil) == .unknown)
    }
}
