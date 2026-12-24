import FouleeDomain
import Foundation
import Testing

/// Whether closing an editor would lose something (#1597).
@Suite("Unsaved changes")
struct UnsavedChangesTests {
    private let squat = RoutineExercise(exercise: StrengthExerciseID(rawValue: "squat"), sets: 5, reps: 5, loadKilograms: 80)
    private let press = RoutineExercise(exercise: StrengthExerciseID(rawValue: "bench-press"), sets: 3, reps: 8, loadKilograms: 60)
    private let legPress = StrengthExerciseID(rawValue: "leg-press")
    private let smithSquat = StrengthExerciseID(rawValue: "smith-machine-squat")

    private var routine: Routine { Routine(id: squat.id, name: "Jambes", content: .strength([squat, press])) }
    private var gym: Gym { Gym(id: squat.id, name: "Salle du centre", emptyWeights: [legPress: 50]) }

    @Test("A routine as it was opened has nothing to lose")
    func untouchedRoutine() {
        #expect(!routine.hasUnsavedChanges(since: routine))
    }

    @Test("Spaces around a routine's name are not a change, another name is")
    func routineName() {
        var edited = routine
        edited.name = " Jambes  "
        #expect(!edited.hasUnsavedChanges(since: routine))
        edited.name = "Jambes lourdes"
        #expect(edited.hasUnsavedChanges(since: routine))
    }

    @Test("An exercise added, removed, moved or retargeted is a change")
    func routineExercises() {
        var retargeted = squat
        retargeted.sets = 4
        let contents: [[RoutineExercise]] = [
            [squat, press, .added(after: [squat, press])],
            [squat],
            [press, squat],
            [retargeted, press],
        ]
        for exercises in contents {
            var edited = routine
            edited.content = .strength(exercises)
            #expect(edited.hasUnsavedChanges(since: routine))
        }
    }

    @Test("An interval plan changed is a change")
    func routineIntervals() {
        let opened = Routine(name: "Fractionné", content: .intervals(sport: .running, plan: .standard))
        var plan = IntervalPlan.standard
        plan.repeats += 1
        var edited = opened
        edited.content = .intervals(sport: .running, plan: plan)
        #expect(!opened.hasUnsavedChanges(since: opened))
        #expect(edited.hasUnsavedChanges(since: opened))
    }

    @Test("A gym as it was opened has nothing to lose, spaces around its name included")
    func untouchedGym() {
        var edited = gym
        #expect(!edited.hasUnsavedChanges(since: gym))
        edited.name = "Salle du centre "
        #expect(!edited.hasUnsavedChanges(since: gym))
    }

    @Test("A gym renamed, or with an empty weight added, changed or removed, has changes")
    func editedGym() {
        var renamed = gym
        renamed.name = "Salle du port"
        #expect(renamed.hasUnsavedChanges(since: gym))

        var added = gym
        added.setEmptyWeight(15, for: smithSquat)
        #expect(added.hasUnsavedChanges(since: gym))

        var changed = gym
        changed.setEmptyWeight(47.5, for: legPress)
        #expect(changed.hasUnsavedChanges(since: gym))

        var removed = gym
        removed.setEmptyWeight(nil, for: legPress)
        #expect(removed.hasUnsavedChanges(since: gym))
    }
}
