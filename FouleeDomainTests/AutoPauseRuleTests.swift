import FouleeDomain
import Foundation
import Testing

/// When a ride pauses at a stop and resumes on the move (#843).
@Suite("Auto-pause rule")
struct AutoPauseRuleTests {
    private let start = Date(timeIntervalSinceReferenceDate: 1_000_000)

    private func at(_ seconds: TimeInterval) -> Date { start.addingTimeInterval(seconds) }

    @Test("No pause before the rider has had time to set off")
    func graceAtStart() {
        var rule = AutoPauseRule(startedAt: start)
        #expect(rule.check(at: at(AutoPauseRule.stopDelay - 1)) == nil)
    }

    @Test("Riding fixes keep the ride going")
    func ridingKeepsGoing() {
        var rule = AutoPauseRule(startedAt: start)
        for second in stride(from: 2.0, through: 30, by: 2) {
            #expect(rule.record(speed: 6, at: at(second)) == nil)
            #expect(rule.check(at: at(second + 1)) == nil)
        }
    }

    @Test("A stop pauses the ride once, after the delay without a riding fix")
    func stopPauses() {
        var rule = AutoPauseRule(startedAt: start)
        _ = rule.record(speed: 6, at: at(10))
        #expect(rule.check(at: at(14)) == nil)
        #expect(rule.check(at: at(15)) == .pause)
        #expect(rule.check(at: at(30)) == nil, "paused once, not again")
    }

    @Test("A slow fix after the delay pauses the ride too")
    func slowFixPauses() {
        var rule = AutoPauseRule(startedAt: start)
        _ = rule.record(speed: 6, at: at(10))
        #expect(rule.record(speed: 0.4, at: at(12)) == nil)
        #expect(rule.record(speed: 0.4, at: at(16)) == .pause)
    }

    @Test("An unknown speed says nothing")
    func unknownSpeed() {
        var rule = AutoPauseRule(startedAt: start)
        #expect(rule.record(speed: -1, at: at(20)) == nil)
        #expect(rule.check(at: at(4)) == nil)
    }

    @Test("Two fast fixes resume the ride; one is not enough")
    func resumes() throws {
        var rule = AutoPauseRule(startedAt: start)
        try #require(rule.check(at: at(10)) == .pause)
        #expect(rule.record(speed: 3, at: at(20)) == nil)
        #expect(rule.record(speed: 3, at: at(23)) == .resume)
        // Riding again, with a fresh wait.
        #expect(rule.check(at: at(27)) == nil)
        #expect(rule.check(at: at(28)) == .pause)
    }

    @Test("A slow fix between two fast ones keeps the ride paused")
    func jitterDoesNotResume() throws {
        var rule = AutoPauseRule(startedAt: start)
        try #require(rule.check(at: at(10)) == .pause)
        #expect(rule.record(speed: 3, at: at(20)) == nil)
        #expect(rule.record(speed: 0.5, at: at(21)) == nil)
        #expect(rule.record(speed: 3, at: at(22)) == nil)
        #expect(rule.record(speed: 3, at: at(23)) == .resume, "two in a row at last")
    }

    @Test("Two fast fixes too far apart keep the ride paused")
    func fastFixesTooFarApart() throws {
        var rule = AutoPauseRule(startedAt: start)
        try #require(rule.check(at: at(10)) == .pause)
        #expect(rule.record(speed: 3, at: at(20)) == nil)
        #expect(rule.record(speed: 3, at: at(20 + AutoPauseRule.resumeWindow + 1)) == nil)
    }

    @Test("A manual pause is never undone by the rule, and a manual resume waits afresh")
    func manualPause() {
        var rule = AutoPauseRule(startedAt: start)
        rule.suspend()
        #expect(rule.record(speed: 8, at: at(10)) == nil)
        #expect(rule.record(speed: 8, at: at(11)) == nil)
        #expect(rule.check(at: at(60)) == nil)
        rule.restart(at: at(100))
        #expect(rule.check(at: at(104)) == nil)
        #expect(rule.check(at: at(105)) == .pause)
    }
}
