import FouleeDomain
import Foundation
import Testing

/// The iPhone outing's counters across its pauses, and its live pace.
@Suite("Outing tally")
struct OutingTallyTests {
    private let start = Date(timeIntervalSinceReferenceDate: 800_000_000)

    @Test("The pedometer's readings count from the segment's start, on top of what was banked")
    func segments() {
        var tally = OutingTally()
        tally.beginSegment()
        tally.record(steps: 500, distanceMeters: 400)
        #expect(tally.steps == 500)
        #expect(tally.distanceMeters == 400)

        tally.bank()
        #expect(tally.steps == 500)

        // After the pause the pedometer starts again from zero.
        tally.beginSegment()
        tally.record(steps: 120, distanceMeters: 90)
        #expect(tally.steps == 620)
        #expect(tally.distanceMeters == 490)
    }

    @Test("A reading left over from a paused segment is dropped by the next one")
    func pausedReadingsNeverCount() {
        var tally = OutingTally()
        tally.beginSegment()
        tally.record(steps: 500, distanceMeters: 400)
        tally.bank()
        // Steps taken while paused, read late.
        tally.record(steps: 30, distanceMeters: 20)
        tally.beginSegment()
        #expect(tally.steps == 500)
        #expect(tally.distanceMeters == 400)
    }

    @Test("The climb adds up across segments, and a repeated reading says so")
    func elevation() {
        var tally = OutingTally()
        tally.beginSegment()
        let outcome1 = tally.record(Elevation(ascent: 12, descent: 3))
        #expect(outcome1)
        let outcome2 = tally.record(Elevation(ascent: 12, descent: 3))
        #expect(!outcome2)
        tally.bank()
        tally.beginSegment()
        let outcome3 = tally.record(Elevation(ascent: 5, descent: 1))
        #expect(outcome3)
        #expect(tally.elevation == Elevation(ascent: 17, descent: 4))
    }

    @Test("A ride's distance is summed along the route, and resumes from the next fix after a pause")
    func alongRoute() {
        var tally = OutingTally(countsDistanceAlongRoute: true)
        tally.beginSegment()
        let first = Coordinate(latitude: 48.85, longitude: 2.35)
        let second = Coordinate(latitude: 48.851, longitude: 2.35)
        let step = RouteDistance.meters(from: first, to: second)
        let outcome4 = tally.record(first)
        #expect(outcome4)
        #expect(tally.distanceMeters == 0)
        let outcome5 = tally.record(second)
        #expect(outcome5)
        #expect(tally.distanceMeters == step)

        // The stretch covered during the pause is not ridden.
        tally.bank()
        tally.beginSegment()
        let outcome6 = tally.record(Coordinate(latitude: 48.852, longitude: 2.35))
        #expect(outcome6)
        #expect(tally.distanceMeters == step)
    }

    @Test("A walk's distance is the pedometer's: a fix adds nothing")
    func fixIgnoredOnFoot() {
        var tally = OutingTally()
        tally.beginSegment()
        let outcome7 = tally.record(Coordinate(latitude: 48.85, longitude: 2.35))
        #expect(!outcome7)
        let outcome8 = tally.record(Coordinate(latitude: 48.851, longitude: 2.35))
        #expect(!outcome8)
        #expect(tally.distanceMeters == 0)
    }

    @Test("An outing taken back starts from what it had counted")
    func takenBack() {
        var tally = OutingTally(steps: 2_000, distanceMeters: 1_500, elevation: Elevation(ascent: 30, descent: 10))
        tally.beginSegment()
        tally.record(steps: 100, distanceMeters: 80)
        var session = SessionRecord(startedAt: start)
        tally.write(to: &session)
        #expect(session.steps == 2_100)
        #expect(session.distanceMeters == 1_580)
        #expect(session.elevationGainMeters == 30)
        #expect(session.elevationLossMeters == 10)
    }

    @Test("The pace reads the outing's counters and returns each kilometre once, as it is crossed")
    func kilometres() {
        var pace = OutingPace()
        #expect(pace.recent == nil)
        var crossed: [Int] = []
        for second in stride(from: 0, through: 720, by: 10) {
            let elapsed = TimeInterval(second)
            let session = SessionRecord(
                startedAt: start, elapsed: elapsed, distanceMeters: elapsed * 3, activity: .running
            )
            if let split = pace.record(session, at: start.addingTimeInterval(elapsed)) { crossed.append(split.kilometre) }
        }
        #expect(crossed == [1, 2])
        #expect(pace.recent != nil)
    }

    @Test("An outing picked up keeps its live pace and tells no kilometre")
    func forgetKilometres() {
        var pace = OutingPace()
        pace.forgetKilometres()
        var crossed = 0
        for second in stride(from: 0, through: 720, by: 10) {
            let elapsed = TimeInterval(second)
            let session = SessionRecord(
                startedAt: start, elapsed: elapsed, distanceMeters: elapsed * 3, activity: .running
            )
            if pace.record(session, at: start.addingTimeInterval(elapsed)) != nil { crossed += 1 }
        }
        #expect(crossed == 0)
        #expect(pace.recent != nil)
    }
}
