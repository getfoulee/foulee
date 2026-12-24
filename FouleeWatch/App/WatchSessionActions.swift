import FouleeDomain
import Foundation

/// What the session's pages do to the outing, built once for a store and
/// handed down at each render: a HealthKit batch redraws the session every
/// few seconds, and it used to make every one of these closures again.
struct WatchSessionActions {
    let togglePause: () -> Void
    let nextStage: () -> Void
    let strength: WatchStrengthActions
    let interval: WatchIntervalActions
    let lock: () -> Void
    let keepSport: () -> Void
    let detectSport: () -> Void
    let stop: () -> Void
    let discard: () -> Void

    /// Unowned: the store keeps these for as long as it lives.
    init(_ store: WatchWorkoutStore) {
        togglePause = { [unowned store] in store.isPaused ? store.resume() : store.pause() }
        nextStage = { [unowned store] in store.advanceTriathlon() }
        strength = WatchStrengthActions(
            startSet: { [unowned store] in store.startSet() },
            finishSet: { [unowned store] in Task { await store.finishSet() } },
            takeRest: { [unowned store] in store.takeRest() },
            switchExercise: { [unowned store] in store.switchExercise(to: $0) },
            switchToNewExercise: { [unowned store] in store.switchToNewExercise(named: $0) },
            endRest: { [unowned store] in store.endRest() },
            adjustRest: { [unowned store] in store.adjustRest(by: $0) },
            chooseRest: { [unowned store] in store.chooseRest($0) },
            library: { [unowned store] in store.strength.exerciseLibrary },
            chooseExercise: { [unowned store] in store.chooseExercise($0) },
            createExercise: { [unowned store] in store.createExercise(named: $0) },
            enterSet: { [unowned store] in store.enterSet(reps: $0, loadKilograms: $1) },
            skipExercise: { [unowned store] in store.skipExercise() },
            addSet: { [unowned store] in store.addPlannedSet() },
            setTarget: { [unowned store] in store.setTarget(reps: $0, loadKilograms: $1) },
            resume: { [unowned store] in store.resume() }
        )
        interval = WatchIntervalActions(
            next: { [unowned store] in Task { await store.nextIntervalStep() } },
            refresh: { [unowned store] in store.refreshNow() }
        )
        lock = { [unowned store] in store.lockScreen() }
        keepSport = { [unowned store] in store.keepSport() }
        detectSport = { [unowned store] in store.detectSportAgain() }
        stop = { [unowned store] in Task { await store.stop() } }
        discard = { [unowned store] in Task { await store.discard() } }
    }
}
