import FouleeDomain
import Foundation
import Testing

/// The time a session has run, pauses left out, on the iPhone and the watch.
@Suite("Session clock")
struct SessionClockTests {
    private let base = Date(timeIntervalSinceReferenceDate: 800_000_000)

    private func at(_ seconds: TimeInterval) -> Date { base.addingTimeInterval(seconds) }

    @Test("A running clock counts from its start, and its basis is that start")
    func running() {
        let clock = SessionClock(startedAt: base)
        #expect(!clock.isPaused)
        #expect(clock.elapsed(at: at(90)) == 90)
        #expect(clock.basis == base)
    }

    @Test("A paused clock stands still and has no basis")
    func paused() {
        var clock = SessionClock(startedAt: base)
        clock.pause(at: at(60))
        #expect(clock.isPaused)
        #expect(clock.elapsed(at: at(60)) == 60)
        #expect(clock.elapsed(at: at(600)) == 60)
        #expect(clock.basis == nil)
    }

    @Test("A resume leaves the pause out, and shifts the basis by it")
    func resumed() {
        var clock = SessionClock(startedAt: base)
        clock.pause(at: at(60))
        clock.resume(at: at(180))
        #expect(!clock.isPaused)
        #expect(clock.pausedDuration == 120)
        #expect(clock.elapsed(at: at(200)) == 80)
        #expect(clock.basis == at(120))
    }

    @Test("Pausing twice keeps the first pause, resuming a running clock does nothing")
    func idempotent() {
        var clock = SessionClock(startedAt: base)
        clock.resume(at: at(10))
        #expect(clock == SessionClock(startedAt: base))
        clock.pause(at: at(20))
        clock.pause(at: at(50))
        #expect(clock.pausedSince == at(20))
    }

    @Test("The time run is never negative, before the start or with a clock set back")
    func neverNegative() {
        var clock = SessionClock(startedAt: base)
        #expect(clock.elapsed(at: at(-5)) == 0)
        clock.pause(at: at(30))
        clock.resume(at: at(20))
        #expect(clock.pausedDuration == 0)
    }

    @Test("A session picked up running: what its builder did not count was paused")
    func pickedUpRunning() {
        let clock = SessionClock(startedAt: base, elapsed: 500, at: at(600), isPaused: false)
        #expect(clock.pausedDuration == 100)
        #expect(!clock.isPaused)
        #expect(clock.elapsed(at: at(660)) == 560)
    }

    @Test("A session picked up paused stands still from the pick-up")
    func pickedUpPaused() {
        let clock = SessionClock(startedAt: base, elapsed: 500, at: at(600), isPaused: true)
        #expect(clock.pausedSince == at(600))
        #expect(clock.elapsed(at: at(900)) == 500)
    }

    @Test("A session picked up with more time run than passed has paused nothing")
    func pickedUpAhead() {
        let clock = SessionClock(startedAt: base, elapsed: 700, at: at(600), isPaused: false)
        #expect(clock.pausedDuration == 0)
    }

    @Test("A clock known only by its time run reads that time, running or paused")
    func fromElapsed() {
        var clock = SessionClock(elapsed: 300, at: at(1_000), isPaused: true)
        #expect(clock.elapsed(at: at(1_000)) == 300)
        #expect(clock.elapsed(at: at(5_000)) == 300)
        #expect(clock.basis == nil)
        clock.resume(at: at(1_060))
        #expect(clock.elapsed(at: at(1_090)) == 330)
        #expect(clock.basis == at(760))
        #expect(SessionClock(elapsed: 300, at: at(1_000), isPaused: false).elapsed(at: at(1_010)) == 310)
    }

    @Test("A stretch that takes over with no pause starts with nothing paused")
    func handedOverRunning() {
        var clock = SessionClock(startedAt: base)
        clock.pause(at: at(10))
        clock.resume(at: at(40))
        let next = clock.handedOver(at: at(100), pausedBefore: 30)
        #expect(next == SessionClock(startedAt: at(100)))
    }

    @Test("A pause that lands during the handover goes to the next stretch, from the pause")
    func handedOverPaused() {
        var clock = SessionClock(startedAt: base)
        clock.pause(at: at(130))
        let next = clock.handedOver(at: at(100), pausedBefore: 0)
        #expect(next.pausedSince == at(130))
        #expect(next.elapsed(at: at(500)) == 30)
    }

    @Test("A pause begun before the boundary stands from the boundary")
    func handedOverPausedBeforeBoundary() {
        var clock = SessionClock(startedAt: base)
        clock.pause(at: at(80))
        let next = clock.handedOver(at: at(100), pausedBefore: 0)
        #expect(next.pausedSince == at(100))
        #expect(next.elapsed(at: at(500)) == 0)
    }

    @Test("A pause that landed and ended during the handover is time the next stretch leaves out")
    func handedOverAfterAPause() {
        var clock = SessionClock(startedAt: base)
        clock.pause(at: at(10))
        clock.resume(at: at(40))
        let pausedBefore = clock.pausedDuration
        clock.pause(at: at(130))
        clock.resume(at: at(160))
        let next = clock.handedOver(at: at(100), pausedBefore: pausedBefore)
        #expect(next.pausedDuration == 30)
        #expect(!next.isPaused)
        #expect(next.elapsed(at: at(200)) == 70)
    }

    @Test("A leg's elapsed time is its clock's, up to its end once closed")
    func segmentElapsed() {
        var leg = WatchWorkoutSegment(
            id: UUID(), activity: .walking, start: base, end: nil, steps: 0, distanceMeters: 0, activeCalories: 0
        )
        leg.pausedDuration = 60
        #expect(leg.elapsed(at: at(600)) == 540)
        leg.pausedSince = at(300)
        #expect(leg.elapsed(at: at(600)) == 240)
        leg.pausedSince = nil
        leg.end = at(400)
        #expect(leg.elapsed(at: at(600)) == 340)
    }
}
