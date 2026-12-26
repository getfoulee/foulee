import Foundation
import Testing
@testable import FouleeDomain

/// The Live Activity is retold at most once every ten seconds (#784).
@Suite("UpdatePacer")
struct UpdatePacerTests {
    private static let start = Date(timeIntervalSinceReferenceDate: 800_000_000)

    /// The seconds after `start` at which `pacer` says to tell, each second
    /// of `seconds` asked in turn.
    private static func told(_ pacer: inout UpdatePacer, at seconds: [TimeInterval], changing: Bool = false) -> [TimeInterval] {
        seconds.filter { second in
            if changing { pacer.noteChange() }
            return pacer.takeDue(at: start.addingTimeInterval(second))
        }
    }

    @Test("Without a keep-alive, nothing changed, nothing is told")
    func quiet() {
        var pacer = UpdatePacer(interval: 10)
        let told = Self.told(&pacer, at: [0, 60])
        #expect(told.isEmpty)
    }

    @Test("With a keep-alive, figures that do not move are retold each time it passes (#1700)")
    func keptAlive() {
        var pacer = UpdatePacer(interval: 10, keepAlive: 300, sentAt: Self.start)
        let told = Self.told(&pacer, at: Array(1 ... 900).map(TimeInterval.init))
        #expect(told == [300, 600, 900])
    }

    @Test("The keep-alive counts from the last telling, whatever told it")
    func keepAliveAfterAChange() {
        var pacer = UpdatePacer(interval: 10, keepAlive: 300, sentAt: Self.start)
        pacer.noteChange()
        let moved = Self.told(&pacer, at: [200])
        #expect(moved == [200])
        let still = Self.told(&pacer, at: Array(201 ... 500).map(TimeInterval.init))
        #expect(still == [500])
    }

    @Test("A first change is told at once")
    func first() {
        var pacer = UpdatePacer(interval: 10)
        pacer.noteChange()
        let told = Self.told(&pacer, at: [0])
        #expect(told == [0])
        #expect(!pacer.hasChanges)
        #expect(pacer.lastSentAt == Self.start)
    }

    @Test("Changes within the interval wait for it, then go as one")
    func throttled() throws {
        var pacer = UpdatePacer(interval: 10, sentAt: Self.start)
        let early = Self.told(&pacer, at: Array(1 ... 9).map(TimeInterval.init), changing: true)
        #expect(early.isEmpty)
        try #require(pacer.hasChanges)
        let later = Self.told(&pacer, at: [10, 11])
        #expect(later == [10])
    }

    @Test("No more than one update every ten seconds over a minute of samples")
    func budget() {
        var pacer = UpdatePacer(interval: 10, sentAt: Self.start)
        let told = Self.told(&pacer, at: Array(1 ... 60).map(TimeInterval.init), changing: true)
        #expect(told == [10, 20, 30, 40, 50, 60])
    }

    @Test("A change of phase told out of turn restarts the interval and clears the changes")
    func phase() {
        var pacer = UpdatePacer(interval: 10, sentAt: Self.start)
        pacer.noteChange()
        pacer.markSent(at: Self.start.addingTimeInterval(8))
        let cleared = Self.told(&pacer, at: [12])
        #expect(cleared.isEmpty)
        pacer.noteChange()
        let next = Self.told(&pacer, at: [17, 18])
        #expect(next == [18])
    }
}
