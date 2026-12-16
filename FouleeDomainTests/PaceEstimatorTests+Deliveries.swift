import Foundation
import Testing
@testable import FouleeDomain

/// How HealthKit hands the distance over, and the first figure of a walk
/// (#1284): late, in batches, sometimes twelve seconds apart.
extension PaceEstimatorTests {
    // MARK: - The first figure of a walk (#1284)

    /// A walk at `speed` m/s whose distance only arrives every `every` seconds,
    /// in one catch-up, while other readings (heart rate) keep coming every
    /// second carrying nothing new. Returns each second's stated pace.
    private func walkDeliveredEvery(
        _ every: Int,
        at speed: Double,
        for seconds: Int,
        into estimator: inout PaceEstimator,
        from start: TimeInterval = 0,
        distance: Double = 0
    ) -> [TimeInterval?] {
        var stated: [TimeInterval?] = []
        var covered = distance
        for second in 1...seconds {
            if second % every == 0 { covered = distance + speed * Double(second) }
            let now = base.addingTimeInterval(start + Double(second))
            estimator.record(MovementSample(date: now, distanceMeters: covered))
            stated.append(estimator.pace(at: now))
        }
        return stated
    }

    /// **The 0'40"/km of a real walk.** HealthKit hands over the first metres
    /// late, as one catch-up, and a second batch follows it within a second.
    /// The first window spanned those two deliveries only — 7 m in 0,3 s, about
    /// 23 m/s — and seeded the filter, which then took a minute to come down.
    @Test("A walk's first pace is a walk's, not a catch-up divided by a blink")
    func aWalkStartIsNotACatchUp() throws {
        var estimator = PaceEstimator(startingAt: base)
        // Heart rate every second, no distance for the first 14 s.
        for second in 1...13 {
            estimator.record(MovementSample(date: base.addingTimeInterval(Double(second)), distanceMeters: 0))
        }
        // Then a 1,3 m/s walk handed over late: its first 9 s at 14 s, the
        // next 5 s of it 0,3 s later.
        estimator.record(MovementSample(date: base.addingTimeInterval(14), distanceMeters: 11.7))
        estimator.record(MovementSample(date: base.addingTimeInterval(14.3), distanceMeters: 18.2))
        var stated: [TimeInterval] = []
        if let pace = estimator.pace(at: base.addingTimeInterval(14.3)) { stated.append(pace) }
        let after = walkDeliveredEvery(3, at: 1.3, for: 60, into: &estimator, from: 14.3, distance: 18.6)
        stated += after.compactMap(\.self)

        // 1,3 m/s is 12'49"/km, 769 s. Nothing faster than a brisk walk, and
        // nothing a walker would not recognise either.
        #expect(stated.allSatisfy { $0 > 600 && $0 < 1_200 }, "stated: \(stated.map(minutesAndSeconds))")
        let last = try #require(stated.last, "a walking pace must be stated")
        #expect(abs(last - 769) < 40, "last stated: \(minutesAndSeconds(last))")
    }

    /// **The dash that never left.** A walk whose distance HealthKit delivers
    /// every twelve seconds looked, between two deliveries, like a stop: past
    /// `stillnessHorizon` without an advance. Every delivery then read as
    /// « setting off again », cleared the window, and left a single reading —
    /// no window, no pace, for the whole walk.
    @Test("A walk delivered every twelve seconds still has a pace", arguments: [11, 12, 15, 18])
    func sparseDeliveriesDoNotHideAWalk(every: Int) throws {
        var estimator = PaceEstimator(startingAt: base)
        let stated = walkDeliveredEvery(every, at: 1.3, for: 120, into: &estimator)

        let last = try #require(stated.last.flatMap { $0 }, "the walk must have a pace")
        #expect(abs(last - 769) < 40, "stated: \(minutesAndSeconds(last))")
        #expect(stated.compactMap(\.self).allSatisfy { $0 > 600 })
    }

    /// A leg opens at its boundary, back-dated by the detection, and its
    /// builder hands over everything since that boundary in its first
    /// delivery. Anchored on the boundary, that first delivery is a walk.
    @Test("After a run, the walk's first pace is a walk's")
    func aWalkAfterARunStartsRight() throws {
        let boundary: TimeInterval = 300
        var estimator = PaceEstimator(startingAt: base.addingTimeInterval(boundary))
        // The switch is confirmed 15 s later; the new leg's first reading
        // carries 20 s of walking at once, the next one comes 0,5 s after.
        estimator.record(MovementSample(date: base.addingTimeInterval(boundary + 20), distanceMeters: 26))
        estimator.record(MovementSample(date: base.addingTimeInterval(boundary + 20.5), distanceMeters: 30))
        let first = try #require(estimator.pace(at: base.addingTimeInterval(boundary + 20.5)))
        let after = walkDeliveredEvery(3, at: 1.3, for: 60, into: &estimator, from: boundary + 20.5, distance: 26.6)
        let stated = [first] + after.compactMap(\.self)

        #expect(abs(first - 769) < 120, "first stated: \(minutesAndSeconds(first))")
        #expect(stated.allSatisfy { $0 > 600 }, "fastest stated: \(minutesAndSeconds(stated.min()))")
    }

    /// Off again after a pause: the first metres come as a catch-up, the next
    /// batch right behind it. A dash until the window means something, then
    /// the walk — never a sprint in between.
    @Test("Resuming a walk shows a dash, then the walk, never a sprint")
    func resumingAWalkIsNotASprint() throws {
        var estimator = PaceEstimator(startingAt: base)
        let walked = run(&estimator, at: 1.3, for: 120)
        // A minute paused: readings keep coming, the distance does not move.
        var now = walked.end
        while now < walked.end + 60 {
            now += 1
            estimator.record(MovementSample(date: base.addingTimeInterval(now), distanceMeters: walked.distance))
        }
        #expect(estimator.pace(at: base.addingTimeInterval(now)) == nil)
        estimator.record(MovementSample(date: base.addingTimeInterval(now + 5), distanceMeters: walked.distance + 6.5))
        estimator.record(MovementSample(date: base.addingTimeInterval(now + 5.4), distanceMeters: walked.distance + 9))
        let atOnce = estimator.pace(at: base.addingTimeInterval(now + 5.4))
        let after = walkDeliveredEvery(2, at: 1.3, for: 40, into: &estimator, from: now + 5.4, distance: walked.distance + 7)
        let stated = after.compactMap(\.self)

        #expect(atOnce == nil, "two deliveries 0,4 s apart are not a window")
        let last = try #require(stated.last)
        #expect(stated.allSatisfy { $0 > 600 }, "fastest stated: \(minutesAndSeconds(stated.min()))")
        #expect(abs(last - 769) < 40)
    }
}
