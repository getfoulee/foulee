import FouleeDomain
import Foundation
import Testing

/// When the iPhone lets go of an outing the wrist no longer tells (#1590).
@Suite("Mirror silence")
struct MirrorSilenceTests {
    private let heardAt = Date(timeIntervalSinceReferenceDate: 800_000_000)

    @Test("A running outing is believed for ten minutes after the wrist's last word")
    func runningBound() {
        #expect(!MirrorSilence.isSilent(heardAt: heardAt, isPaused: false, now: heardAt))
        #expect(!MirrorSilence.isSilent(heardAt: heardAt, isPaused: false, now: heardAt.addingTimeInterval(10 * 60 - 1)))
        #expect(MirrorSilence.isSilent(heardAt: heardAt, isPaused: false, now: heardAt.addingTimeInterval(10 * 60)))
    }

    @Test("A pause, told once, is believed for fifteen minutes")
    func pausedBound() {
        #expect(!MirrorSilence.isSilent(heardAt: heardAt, isPaused: true, now: heardAt.addingTimeInterval(10 * 60)))
        #expect(!MirrorSilence.isSilent(heardAt: heardAt, isPaused: true, now: heardAt.addingTimeInterval(15 * 60 - 1)))
        #expect(MirrorSilence.isSilent(heardAt: heardAt, isPaused: true, now: heardAt.addingTimeInterval(15 * 60)))
    }

    @Test("A pause never expires sooner than a running outing")
    func pauseIsNoShorter() {
        #expect(MirrorSilence.pausedBound >= MirrorSilence.bound)
    }

    @Test("What is left counts down from the last word, and goes negative past the bound")
    func remaining() {
        #expect(MirrorSilence.remaining(heardAt: heardAt, isPaused: false, now: heardAt.addingTimeInterval(60)) == 9 * 60)
        #expect(MirrorSilence.remaining(heardAt: heardAt, isPaused: false, now: heardAt.addingTimeInterval(11 * 60)) == -60)
    }

    @Test("A clock set back since the last word does not shorten the wait")
    func clockSetBack() {
        #expect(!MirrorSilence.isSilent(heardAt: heardAt, isPaused: false, now: heardAt.addingTimeInterval(-3_600)))
    }
}
