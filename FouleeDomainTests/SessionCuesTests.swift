@testable import FouleeDomain
import Foundation
import Testing

/// What a session says aloud, decided from two readings of it.
@Suite("Session cues")
struct SessionCuesTests {
    private let first = KilometreSplit(kilometre: 1, duration: 342, activities: [.running])
    private let second = KilometreSplit(kilometre: 2, duration: 330, activities: [.running])
    private let effort = IntervalStep(kind: .work, goal: .time(90), repetition: 1)
    private let recovery = IntervalStep(kind: .recovery, goal: .distance(meters: 400), repetition: 1)

    private func moment(
        kilometre: KilometreSplit? = nil,
        isPaused: Bool = false,
        isEnding: Bool = false,
        stepIndex: Int? = nil,
        step: IntervalStep? = nil
    ) -> SessionCues.Moment {
        SessionCues.Moment(
            lastKilometre: kilometre, isPaused: isPaused, isEnding: isEnding, intervalStepIndex: stepIndex, intervalStep: step
        )
    }

    @Test("Nothing changed, nothing said")
    func nothing() {
        let same = moment(kilometre: first, stepIndex: 1, step: effort)
        #expect(SessionCues.cues(from: same, to: same).isEmpty)
    }

    @Test("A kilometre crossed is said, the first and the next")
    func kilometre() {
        #expect(SessionCues.cues(from: moment(), to: moment(kilometre: first)) == [.kilometre(first)])
        #expect(SessionCues.cues(from: moment(kilometre: first), to: moment(kilometre: second)) == [.kilometre(second)])
    }

    @Test("Kilometres that stop being announced say nothing")
    func kilometreGone() {
        #expect(SessionCues.cues(from: moment(kilometre: first), to: moment()).isEmpty)
        #expect(SessionCues.kilometre(after: first, now: first) == nil)
    }

    @Test("The pause and the resume are said")
    func pauseAndResume() {
        #expect(SessionCues.cues(from: moment(), to: moment(isPaused: true)) == [.paused])
        #expect(SessionCues.cues(from: moment(isPaused: true), to: moment()) == [.resumed])
    }

    @Test("The end of the outing is not a pause")
    func endIsNotAPause() {
        #expect(SessionCues.cues(from: moment(), to: moment(isPaused: true, isEnding: true)).isEmpty)
        #expect(SessionCues.cues(from: moment(isPaused: true), to: moment(isEnding: true)).isEmpty)
        // Ending alone says nothing either.
        #expect(SessionCues.cues(from: moment(), to: moment(isEnding: true)).isEmpty)
    }

    @Test("A new interval step is said, the plan's first and its end are not a step")
    func intervalStep() {
        let started = SessionCues.cues(from: moment(), to: moment(stepIndex: 0, step: effort))
        #expect(started == [.intervalStep(effort)])
        let next = SessionCues.cues(from: moment(stepIndex: 0, step: effort), to: moment(stepIndex: 1, step: recovery))
        #expect(next == [.intervalStep(recovery)])
        // Past the last step there is none to say.
        #expect(SessionCues.cues(from: moment(stepIndex: 1, step: recovery), to: moment(stepIndex: 2)).isEmpty)
        // The same step read again is said once.
        #expect(SessionCues.cues(from: moment(stepIndex: 1, step: recovery), to: moment(stepIndex: 1, step: recovery)).isEmpty)
    }

    @Test("A reading that crosses a kilometre and opens a step says the kilometre first")
    func order() {
        let cues = SessionCues.cues(
            from: moment(stepIndex: 0, step: effort),
            to: moment(kilometre: first, isPaused: true, stepIndex: 1, step: recovery)
        )
        #expect(cues == [.kilometre(first), .intervalStep(recovery), .paused])
    }

    @Test("Each cue is said in the words both devices use")
    func spoken() {
        let french = Locale(identifier: "fr")
        #expect(SessionCue.paused.spoken(locale: french) == SpokenCue.paused(locale: french))
        #expect(SessionCue.resumed.spoken(locale: french) == SpokenCue.resumed(locale: french))
        #expect(SessionCue.kilometre(first).spoken() == first.announcement)
        #expect(SessionCue.intervalStep(effort).spoken(locale: french) == effort.announcement(locale: french))
    }

    @Test("A watch session's moment reads its announced kilometres, its pause and its step")
    func watchMoment() {
        var metrics = WatchWorkoutMetrics.empty(for: .running)
        metrics.splits = [first, KilometreSplit(kilometre: 2, duration: 200, activities: [.cycling])]
        metrics.isPaused = true
        let read = SessionCues.Moment(metrics, isEnding: true)
        // A kilometre ridden is not announced (#1020).
        #expect(read == moment(kilometre: first, isPaused: true, isEnding: true))
    }
}
