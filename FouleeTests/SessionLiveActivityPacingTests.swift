import FouleeDomain
import Foundation
import Testing
@testable import Foulee

/// The Lock Screen marks a running outing stale when it is told nothing for
/// `staleAfter`. An outing standing still (yoga, strength, a halt without a
/// pause) is told before that (#1700): its app is running.
@Suite("SessionLiveActivity pacing")
struct SessionLiveActivityPacingTests {
    private let start = Date(timeIntervalSince1970: 1_700_000_000)

    @Test("An hour without a figure moving never leaves the Lock Screen untold until the stale date")
    func stillOutingStaysFresh() throws {
        var pacer = SessionLiveActivity.pacer(sentAt: start)
        // The store asks on every tick of its clock, and no figure moves.
        let told = (1 ... 3_600).map(TimeInterval.init).filter { pacer.takeDue(at: start.addingTimeInterval($0)) }

        try #require(!told.isEmpty)
        let gaps = zip([0] + told, told + [3_600]).map { $1 - $0 }
        let longest = try #require(gaps.max())
        #expect(longest < SessionLiveActivity.staleAfter)
    }

    @Test("Figures that move are still told every ten seconds at most")
    func movingOutingKeepsItsPace() {
        var pacer = SessionLiveActivity.pacer(sentAt: start)
        let told = (1 ... 30).map(TimeInterval.init).filter {
            pacer.noteChange()
            return pacer.takeDue(at: start.addingTimeInterval($0))
        }
        #expect(told == [10, 20, 30])
    }
}
