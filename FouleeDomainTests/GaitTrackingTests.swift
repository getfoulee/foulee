@testable import FouleeDomain
import Foundation
import Testing

/// The walk and the run of one outing: what the screen names, what waits to
/// be recorded, what the wearer kept.
@Suite("Gait tracking")
struct GaitTrackingTests {
    private let base = Date(timeIntervalSinceReferenceDate: 800_000_000)

    private func at(_ seconds: TimeInterval) -> Date { base.addingTimeInterval(seconds) }

    /// A change to `activity` begun at `began`, decided at `decided`.
    private func change(to activity: SessionActivity, began: TimeInterval, decided: TimeInterval) -> ActivitySwitchDetector.Switch {
        ActivitySwitchDetector.Switch(activity: activity, date: at(began), confirmedAt: at(decided))
    }

    /// A walk on which a run was detected at 70, begun at 60.
    private func walkWithARunWaiting() -> GaitTracking {
        var gait = GaitTracking(showing: .walking)
        _ = gait.detected(change(to: .running, began: 60, decided: 70), recording: .walking, isChangingLeg: false)
        return gait
    }

    @Test("A detected change is named at once and waits to be recorded")
    func detected() {
        let gait = walkWithARunWaiting()
        #expect(gait.shown == .running)
        #expect(gait.pending?.activity == .running)
    }

    @Test("A change back to the sport recorded cancels the one waiting")
    func backToTheRecordedSport() {
        var gait = walkWithARunWaiting()
        let followed = gait.detected(change(to: .walking, began: 80, decided: 85), recording: .walking, isChangingLeg: false)
        #expect(followed)
        #expect(gait.shown == .walking)
        #expect(gait.pending == nil)
    }

    @Test("While a leg is being changed, a change back to the sport recorded is kept, then settled")
    func duringALegChange() {
        var gait = walkWithARunWaiting()
        let run = gait.takeDue(at: at(70 + GaitTracking.minimumRunDuration))
        #expect(run?.activity == .running)

        // The walk is still the leg recorded while the run's leg is written.
        _ = gait.detected(change(to: .walking, began: 120, decided: 125), recording: .walking, isChangingLeg: true)
        #expect(gait.pending?.activity == .walking)

        // The leg now records the run: the walk detected meanwhile stands.
        gait.settle(recording: .running)
        #expect(gait.pending?.activity == .walking)

        // Had the change not gone through, the walk would be moot.
        gait.settle(recording: .walking)
        #expect(gait.pending == nil)
    }

    @Test("A sport that never switches by itself ignores the detection")
    func sportThatNeverSwitches() {
        var gait = GaitTracking(showing: .hiking)
        let followed = gait.detected(change(to: .running, began: 60, decided: 70), recording: .hiking, isChangingLeg: false)
        #expect(!followed)
        #expect(gait.shown == .hiking)
        #expect(gait.pending == nil)
        #expect(gait.detection(recording: .hiking) == nil)
    }

    @Test("A pause during a change waiting drops it and shows the sport Santé still receives")
    func pauseDuringAPendingSwitch() {
        var gait = walkWithARunWaiting()
        gait.pause(recording: .walking)
        #expect(gait.shown == .walking)
        #expect(gait.pending == nil)
        // Nothing is cut later, however long the pause.
        let outcome9 = gait.takeDue(at: at(10_000))
        #expect(outcome9 == nil)
    }

    @Test("After that pause a run detected again is named and waits as usual")
    func detectionAfterThePause() {
        var gait = walkWithARunWaiting()
        gait.pause(recording: .walking)
        gait.show(.walking)
        _ = gait.detected(change(to: .running, began: 300, decided: 305), recording: .walking, isChangingLeg: false)
        #expect(gait.shown == .running)
        let outcome10 = gait.takeDue(at: at(305 + GaitTracking.minimumRunDuration))?.date == at(300)
        #expect(outcome10)
    }

    @Test("A run waits 45 s from the decision, a walk 15 s, never from the back-dated boundary")
    func holdsBeforeItIsRecorded() {
        #expect(GaitTracking.minimumLegDuration(becoming: .running) == 45)
        #expect(GaitTracking.minimumLegDuration(becoming: .walking) == 15)

        // Begun at 10, noticed at 70: 44 s after the decision is too early,
        // though 104 s after the boundary.
        var gait = GaitTracking(showing: .walking)
        _ = gait.detected(change(to: .running, began: 10, decided: 70), recording: .walking, isChangingLeg: false)
        let outcome11 = gait.takeDue(at: at(114))
        #expect(outcome11 == nil)
        #expect(gait.pending != nil)
        let outcome12 = gait.takeDue(at: at(115))
        #expect(outcome12?.activity == .running)
        #expect(gait.pending == nil)

        var back = GaitTracking(showing: .running)
        _ = back.detected(change(to: .walking, began: 200, decided: 200), recording: .running, isChangingLeg: false)
        let outcome13 = back.takeDue(at: at(214))
        #expect(outcome13 == nil)
        let outcome14 = back.takeDue(at: at(215))
        #expect(outcome14?.activity == .walking)
    }

    @Test("« Garder » keeps the sport recorded, drops the change waiting and ignores the detection")
    func keep() {
        var gait = walkWithARunWaiting()
        #expect(gait.detection(recording: .walking) == .automatic(recording: .walking))
        let outcome15 = gait.keep(recording: .walking)
        #expect(outcome15)
        #expect(gait.keepsSport)
        #expect(gait.shown == .walking)
        #expect(gait.pending == nil)
        #expect(gait.detection(recording: .walking) == .kept(.walking))

        let followed = gait.detected(change(to: .running, began: 90, decided: 95), recording: .walking, isChangingLeg: false)
        #expect(!followed)
        #expect(gait.shown == .walking)
        // Kept already: a second « Garder » changes nothing.
        let outcome16 = gait.keep(recording: .walking)
        #expect(!outcome16)
    }

    @Test("« Garder » does nothing for a sport that never switches")
    func keepWithoutDetection() {
        var gait = GaitTracking(showing: .cycling)
        let outcome17 = gait.keep(recording: .cycling)
        #expect(!outcome17)
        #expect(!gait.keepsSport)
    }

    @Test("« Détection auto » follows the pace again, and only after « Garder »")
    func detectAgain() {
        var gait = GaitTracking(showing: .walking)
        let outcome18 = gait.detectAgain()
        #expect(!outcome18)
        _ = gait.keep(recording: .walking)
        let outcome19 = gait.detectAgain()
        #expect(outcome19)
        #expect(!gait.keepsSport)
        #expect(gait.detection(recording: .walking) == .automatic(recording: .walking))
    }

    @Test("Dropping the change waiting leaves the sport shown and the sport kept")
    func dropPending() {
        var gait = walkWithARunWaiting()
        gait.dropPending()
        #expect(gait.pending == nil)
        #expect(gait.shown == .running)
    }
}
