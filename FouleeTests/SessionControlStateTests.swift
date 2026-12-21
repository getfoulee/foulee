import Foundation
import Testing
@testable import Foulee

/// « Arrêter » held (#1211, #1419): a quick tap or an interrupted hold ends
/// nothing, and a full hold ends the session once.
@Suite("Hold to stop")
struct StopHoldTests {
    private let start = Date(timeIntervalSince1970: 1_754_000_000)

    @Test("A quick tap ends nothing and says how")
    func quickTap() {
        var hold = StopHold()
        hold.press(at: start)
        #expect(hold.isHolding)
        let saysHow = hold.release(at: start.addingTimeInterval(0.2))
        #expect(saysHow)
        #expect(hold.phase == .idle)
    }

    @Test("A hold lifted just before the ring fills ends nothing")
    func interruptedHold() {
        var hold = StopHold()
        hold.press(at: start)
        let saysHow = hold.release(at: start.addingTimeInterval(StopHold.duration - 0.01))
        #expect(saysHow)
        #expect(hold.phase == .idle)
    }

    @Test("A full hold ends once, whatever reports the completion again")
    func fullHoldEndsOnce() {
        var hold = StopHold()
        hold.press(at: start)
        let ended = hold.complete()
        #expect(ended)
        // The finger lifted after the ring filled: no hint.
        let saysHow = hold.release(at: start.addingTimeInterval(StopHold.duration + 0.1))
        #expect(!saysHow)
        // The gesture and VoiceOver both reporting an end.
        let endedAgain = hold.complete()
        #expect(!endedAgain)
        #expect(hold.phase == .ended)
    }

    @Test("The finger lifted at the full second, before the completion lands, still ends once")
    func releaseBeforeCompletion() {
        var hold = StopHold()
        hold.press(at: start)
        let saysHow = hold.release(at: start.addingTimeInterval(StopHold.duration))
        #expect(!saysHow)
        let ended = hold.complete()
        #expect(ended)
        let endedAgain = hold.complete()
        #expect(!endedAgain)
    }

    @Test("Once ended, a new press starts no hold")
    func pressAfterEnd() {
        var hold = StopHold()
        let ended = hold.complete()
        #expect(ended)
        hold.press(at: start)
        #expect(!hold.isHolding)
        let saysHow = hold.release(at: start.addingTimeInterval(0.1))
        #expect(!saysHow)
    }

    @Test("VoiceOver's action ends without a hold, once")
    func accessibleAction() {
        var hold = StopHold()
        let ended = hold.complete()
        #expect(ended)
        let endedAgain = hold.complete()
        #expect(!endedAgain)
    }

    @Test("An end that did not go through can be asked again")
    func rearm() {
        var hold = StopHold()
        let ended = hold.complete()
        #expect(ended)
        hold.rearm()
        #expect(hold.phase == .idle)
        let endedAgain = hold.complete()
        #expect(endedAgain)
    }

    @Test("Rearming a hold under way leaves it holding")
    func rearmWhileHolding() {
        var hold = StopHold()
        hold.press(at: start)
        hold.rearm()
        #expect(hold.isHolding)
    }
}

/// « Pause » and « Reprendre » on an Apple Watch outing (#1419): the buttons
/// follow what the watch confirmed, and a request lost on the way says so.
@Suite("Mirrored controls")
struct MirroredControlStateTests {
    @Test("A pause waits for the watch, then follows it")
    func pauseConfirmed() {
        var state = MirroredControlState()
        let asked = state.ask(pausing: true)
        #expect(asked)
        state.sent(delivered: true)
        #expect(state.isWaiting)
        // A batch still running: not yet confirmed.
        state.heard(isPaused: false)
        #expect(state.isWaiting)
        state.heard(isPaused: true)
        #expect(!state.isWaiting)
    }

    @Test("A second tap while the watch has not answered sends nothing")
    func secondTapIgnored() {
        var state = MirroredControlState()
        let asked = state.ask(pausing: true)
        #expect(asked)
        let askedAgain = state.ask(pausing: false)
        #expect(!askedAgain)
        #expect(state.pendingPause == true)
    }

    @Test("A request that never left says the watch is out of reach")
    func linkLost() {
        var state = MirroredControlState()
        let asked = state.ask(pausing: true)
        #expect(asked)
        state.sent(delivered: false)
        #expect(state.isLinkLost)
        #expect(!state.isWaiting)
        // The watch heard again: the notice goes.
        state.heard(isPaused: false)
        #expect(!state.isLinkLost)
    }

    @Test("A stop that never left says so, one that left clears it")
    func stopDelivery() {
        var state = MirroredControlState()
        state.stopSent(delivered: false)
        #expect(state.isLinkLost)
        state.stopSent(delivered: true)
        #expect(!state.isLinkLost)
    }

    @Test("No answer in time: the button answers again")
    func expire() {
        var state = MirroredControlState()
        let asked = state.ask(pausing: true)
        #expect(asked)
        state.sent(delivered: true)
        // An older wait running out does not drop a newer request.
        state.expire(pausing: false)
        #expect(state.isWaiting)
        state.expire(pausing: true)
        #expect(!state.isWaiting)
    }
}
