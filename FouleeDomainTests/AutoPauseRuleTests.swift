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
        #expect(rule.check(at: at(10 + AutoPauseRule.stopDelay - 1)) == nil)
        #expect(rule.check(at: at(10 + AutoPauseRule.stopDelay)) == .pause)
        #expect(rule.check(at: at(60)) == nil, "paused once, not again")
    }

    @Test("A slow fix after the delay pauses the ride too")
    func slowFixPauses() {
        var rule = AutoPauseRule(startedAt: start)
        _ = rule.record(speed: 6, at: at(10))
        #expect(rule.record(speed: 0.4, at: at(12)) == nil)
        #expect(rule.record(speed: 0.4, at: at(10 + AutoPauseRule.stopDelay + 1)) == .pause)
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
        try #require(rule.check(at: at(20)) == .pause)
        #expect(rule.record(speed: 3, at: at(30)) == nil)
        #expect(rule.record(speed: 3, at: at(33)) == .resume)
        // Riding again, with a fresh wait.
        #expect(rule.check(at: at(33 + AutoPauseRule.stopDelay - 1)) == nil)
        #expect(rule.check(at: at(33 + AutoPauseRule.stopDelay)) == .pause)
    }

    @Test("A slow fix between two fast ones keeps the ride paused")
    func jitterDoesNotResume() throws {
        var rule = AutoPauseRule(startedAt: start)
        try #require(rule.check(at: at(20)) == .pause)
        #expect(rule.record(speed: 3, at: at(30)) == nil)
        #expect(rule.record(speed: 0.5, at: at(31)) == nil)
        #expect(rule.record(speed: 3, at: at(32)) == nil)
        #expect(rule.record(speed: 3, at: at(33)) == .resume, "two in a row at last")
    }

    @Test("Two fast fixes too far apart keep the ride paused")
    func fastFixesTooFarApart() throws {
        var rule = AutoPauseRule(startedAt: start)
        try #require(rule.check(at: at(20)) == .pause)
        #expect(rule.record(speed: 3, at: at(30)) == nil)
        #expect(rule.record(speed: 3, at: at(30 + AutoPauseRule.resumeWindow + 1)) == nil)
    }

    @Test("A manual pause is never undone by the rule, and a manual resume waits afresh from the first fix")
    func manualPause() {
        var rule = AutoPauseRule(startedAt: start)
        rule.suspend()
        #expect(rule.record(speed: 8, at: at(10)) == nil)
        #expect(rule.record(speed: 8, at: at(11)) == nil)
        #expect(rule.check(at: at(60)) == nil)
        rule.restart()
        #expect(rule.record(speed: 0.2, at: at(100)) == nil)
        #expect(rule.check(at: at(100 + AutoPauseRule.stopDelay - 1)) == nil)
        #expect(rule.check(at: at(100 + AutoPauseRule.stopDelay)) == .pause)
    }

    @Test("After a manual resume, a GPS slow to come back does not pause the ride on the move")
    func manualResumeWaitsForTheGPS() {
        var rule = AutoPauseRule(startedAt: start)
        rule.suspend()
        rule.restart()
        // Riding off at once; the GPS, lowered for the pause, gives its
        // first fix forty seconds later.
        for second in stride(from: 101.0, through: 139, by: 1) {
            #expect(rule.check(at: at(second)) == nil)
        }
        #expect(rule.record(speed: 6, at: at(140)) == nil)
        #expect(rule.check(at: at(141)) == nil)
        // From there a stop pauses as it always does.
        #expect(rule.check(at: at(140 + AutoPauseRule.stopDelay)) == .pause)
    }

    // MARK: - A ride as the route recorder reports it (#1563)

    /// The route keeps one fix every eight metres (`RouteRecorder`).
    private static let fixSpacing = 8.0

    /// Ride at `kilometresPerHour` from `from` to `until`, a fix every eight
    /// metres and a tick every second, and collect what the rule decides.
    /// `skipping` drops fixes by their index, as a missed or rejected fix.
    private func ride(
        _ rule: inout AutoPauseRule,
        at kilometresPerHour: Double,
        from: TimeInterval,
        until: TimeInterval,
        skipping: Set<Int> = []
    ) -> [AutoPauseRule.Decision] {
        let speed = kilometresPerHour / 3.6
        let gap = Self.fixSpacing / speed
        var decisions: [AutoPauseRule.Decision] = []
        var nextFix = from + gap
        var index = 0
        for second in stride(from: from + 1, through: until, by: 1) {
            while nextFix <= second {
                if !skipping.contains(index), let decision = rule.record(speed: speed, at: at(nextFix)) {
                    decisions.append(decision)
                }
                index += 1
                nextFix += gap
            }
            if let decision = rule.check(at: at(second)) { decisions.append(decision) }
        }
        return decisions
    }

    /// Stand still from `from` to `until`: no fix, a tick every second.
    private func wait(
        _ rule: inout AutoPauseRule,
        from: TimeInterval,
        until: TimeInterval
    ) -> [AutoPauseRule.Decision] {
        stride(from: from + 1, through: until, by: 1).compactMap { rule.check(at: at($0)) }
    }

    @Test("A steep climb at walking pace is never paused", arguments: [4.0, 4.5, 5.0])
    func slowClimb(kilometresPerHour: Double) {
        var rule = AutoPauseRule(startedAt: start)
        #expect(ride(&rule, at: kilometresPerHour, from: 0, until: 600).isEmpty)
    }

    @Test("A climb that loses one fix in three is not paused", arguments: [4.0, 5.0])
    func slowClimbWithMissedFixes(kilometresPerHour: Double) {
        var rule = AutoPauseRule(startedAt: start)
        let missed = Set(stride(from: 2, to: 200, by: 3))
        #expect(ride(&rule, at: kilometresPerHour, from: 0, until: 600, skipping: missed).isEmpty)
    }

    @Test("A climb paused by a breather resumes at the pace of the climb")
    func climbResumesAfterAStop() {
        var rule = AutoPauseRule(startedAt: start)
        #expect(ride(&rule, at: 4, from: 0, until: 60).isEmpty)
        #expect(wait(&rule, from: 60, until: 120) == [.pause])
        #expect(ride(&rule, at: 4, from: 120, until: 300) == [.resume])
    }

    @Test("A short tunnel is ridden through without a pause")
    func shortTunnel() {
        var rule = AutoPauseRule(startedAt: start)
        #expect(ride(&rule, at: 25, from: 0, until: 60).isEmpty)
        // Twelve seconds without a fix, then fixes again 80 m further.
        #expect(wait(&rule, from: 60, until: 72).isEmpty)
        #expect(ride(&rule, at: 25, from: 72, until: 120).isEmpty)
    }

    @Test("A long tunnel pauses, and its exit resumes within seconds")
    func longTunnel() {
        var rule = AutoPauseRule(startedAt: start)
        #expect(ride(&rule, at: 25, from: 0, until: 60).isEmpty)
        #expect(wait(&rule, from: 60, until: 120) == [.pause])
        #expect(ride(&rule, at: 25, from: 120, until: 123) == [.resume])
    }

    @Test("A red light pauses the ride, and setting off resumes it")
    func redLight() {
        var rule = AutoPauseRule(startedAt: start)
        #expect(ride(&rule, at: 20, from: 0, until: 60).isEmpty)
        // The last fix came within two seconds of the wheels stopping.
        #expect(wait(&rule, from: 60, until: 60 + AutoPauseRule.stopDelay - 2).isEmpty)
        #expect(wait(&rule, from: 60 + AutoPauseRule.stopDelay - 2, until: 105) == [.pause])
        #expect(ride(&rule, at: 12, from: 105, until: 115) == [.resume])
        #expect(ride(&rule, at: 20, from: 115, until: 180).isEmpty)
    }

    @Test("A fix drifting at a standstill does not resume the ride")
    func driftAtAStandstill() {
        var rule = AutoPauseRule(startedAt: start)
        #expect(wait(&rule, from: 0, until: 30) == [.pause])
        #expect(rule.record(speed: 0.3, at: at(40)) == nil)
        #expect(rule.record(speed: 1.5, at: at(50)) == nil)
        #expect(rule.record(speed: 0.2, at: at(55)) == nil)
        #expect(rule.record(speed: 1.5, at: at(90)) == nil)
    }
}
