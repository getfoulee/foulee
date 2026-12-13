import Foundation
import FouleeDomain
@testable import FouleeWatch
import Testing

/// Each strength phase has one action, pinned at the bottom (#1033).
struct WatchStrengthPrimaryActionTests {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func status(
        restUntil: Date? = nil,
        setStartedAt: Date? = nil,
        awaitsChoice: Bool = false
    ) -> StrengthStatus {
        StrengthStatus(
            sets: 1,
            restUntil: restUntil,
            setStartedAt: setStartedAt,
            awaitsChoice: awaitsChoice,
            rest: RestDuration(seconds: 90)
        )
    }

    @Test("A set under way ends on « Série terminée »")
    func duringASet() {
        #expect(status(setStartedAt: now).primaryAction == .finishSet)
    }

    @Test("A free set just done offers « Repos »")
    func afterAFreeSet() {
        #expect(status(awaitsChoice: true).primaryAction == .rest)
    }

    @Test("A rest and the wait for a set start the next one")
    func restAndWait() {
        #expect(status(restUntil: now.addingTimeInterval(60)).primaryAction == .startSet)
        #expect(status().primaryAction == .startSet)
    }
}
