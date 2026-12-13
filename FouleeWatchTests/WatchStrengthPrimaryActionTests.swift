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

/// VoiceOver names the exercise and the set to come (#1035).
struct WatchStrengthSpokenSetTests {
    @Test("The heading says the exercise and the next set's number")
    func exerciseAndSet() {
        var status = StrengthStatus(sets: 2, rest: RestDuration(seconds: 90))
        status.exerciseName = "Presse à cuisses"
        #expect(status.spokenNextSet == String(localized: "Presse à cuisses, série 3"))
        #expect(status.spokenNextSet.contains("Presse à cuisses"))
        #expect(status.spokenNextSet.contains("3"))
    }

    @Test("Without an exercise the heading says only the set")
    func setAlone() {
        let status = StrengthStatus(sets: 0, rest: RestDuration(seconds: 90))
        #expect(status.spokenNextSet == String(localized: "Série 1"))
    }
}
