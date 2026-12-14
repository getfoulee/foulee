import Foundation
import Testing
@testable import FouleeDomain

/// The plain measure behind « no phantom run » (issue #390): two distances and
/// two dates, interpolated at both ends of the stretch.
@Suite("Distance trail")
struct DistanceTrailTests {
    private let base = Date(timeIntervalSince1970: 1_754_000_000)

    private func at(_ offset: TimeInterval) -> Date { base.addingTimeInterval(offset) }

    @Test("A stretch's speed is its distance over its time, interpolated at both ends")
    func trailSpeed() {
        var trail = DistanceTrail()
        trail.record(MovementSample(date: at(0), distanceMeters: 0))
        trail.record(MovementSample(date: at(100), distanceMeters: 300))
        trail.record(MovementSample(date: at(200), distanceMeters: 600))
        #expect(trail.speed(from: at(50), to: at(150)) == 3)
    }

    @Test("A trail that began after the stretch, or a stretch too short, says nothing")
    func trailSaysNothingWithoutEvidence() {
        var trail = DistanceTrail()
        trail.record(MovementSample(date: at(100), distanceMeters: 0))
        trail.record(MovementSample(date: at(200), distanceMeters: 300))
        #expect(trail.speed(from: at(50), to: at(200)) == nil)
        #expect(trail.speed(from: at(150), to: at(155)) == nil)
    }
}
