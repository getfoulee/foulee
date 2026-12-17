import Foundation

/// What the screen shows of a strength session (#876): the sets done, the
/// rest in progress, and the rest the next set will get.
nonisolated public struct StrengthStatus: Equatable, Sendable {
    public var sets: Int
    /// When the rest in progress ends; `nil` outside a rest.
    public var restUntil: Date?
    /// When the rest in progress started, at the end of the set: the rest
    /// may have been lengthened or shortened since (#1362).
    public var restSince: Date?
    /// Since when the next set waits for « Commencer la série »; `nil`
    /// during a set or a rest.
    public var readySince: Date?
    /// When the set under way started; `nil` outside a set (#994).
    public var setStartedAt: Date?
    /// A set of a free session just done, waiting for « Repos » or « Autre
    /// exercice » (#981).
    public var awaitsChoice = false
    public var rest: RestDuration
    /// The reps and load of the set just done, as entered (#997): « Fait ».
    public var doneReps: Int?
    public var doneLoadKilograms: Double?
    /// The session so far, exercise by exercise in the order done (#997):
    /// what the summary lists when it ends.
    public var recap: [StrengthRecapLine] = []
    /// « La dernière fois : 10 × 40 kg » for the next set's exercise (#997).
    public var lastTime: String?
    /// The exercise of the last set, which the next one carries (#878).
    public var exerciseName: String?
    /// The last set's reps and load, and what its exercise is done with (#877).
    public var reps: Int?
    public var loadKilograms: Double?
    public var equipment: StrengthEquipment?
    /// What the last set's bar or machine weighs empty in the gym chosen
    /// (#984): the load is then entered as the plates added.
    public var emptyWeight: Double?
    /// Under a routine (#884): its name, the set to do next, and how far.
    public var routineName: String?
    public var planned: PlannedSet?
    public var plannedExerciseName: String?
    public var plannedCount: Int?

    public init(
        sets: Int,
        restUntil: Date? = nil,
        restSince: Date? = nil,
        readySince: Date? = nil,
        setStartedAt: Date? = nil,
        awaitsChoice: Bool = false,
        rest: RestDuration,
        doneReps: Int? = nil,
        doneLoadKilograms: Double? = nil,
        recap: [StrengthRecapLine] = [],
        lastTime: String? = nil,
        exerciseName: String? = nil,
        reps: Int? = nil,
        loadKilograms: Double? = nil,
        equipment: StrengthEquipment? = nil,
        emptyWeight: Double? = nil,
        routineName: String? = nil,
        planned: PlannedSet? = nil,
        plannedExerciseName: String? = nil,
        plannedCount: Int? = nil
    ) {
        self.sets = sets
        self.restUntil = restUntil
        self.restSince = restSince
        self.readySince = readySince
        self.setStartedAt = setStartedAt
        self.awaitsChoice = awaitsChoice
        self.rest = rest
        self.doneReps = doneReps
        self.doneLoadKilograms = doneLoadKilograms
        self.recap = recap
        self.lastTime = lastTime
        self.exerciseName = exerciseName
        self.reps = reps
        self.loadKilograms = loadKilograms
        self.equipment = equipment
        self.emptyWeight = emptyWeight
        self.routineName = routineName
        self.planned = planned
        self.plannedExerciseName = plannedExerciseName
        self.plannedCount = plannedCount
    }

    /// A set just done, or a rest: the screen shows the rest page. The wait
    /// for a set has its own page, and a set its figures (#994).
    public var isBetweenSets: Bool {
        awaitsChoice || restUntil != nil
    }

    /// The phase's one action, pinned at the bottom of the page (#1033).
    public enum PrimaryAction: Equatable {
        /// « Repos », once a set of a free session is done.
        case rest
        /// « Série terminée », during a set.
        case finishSet
        /// « Commencer la série », during a rest or the wait for a set.
        case startSet
    }

    public var primaryAction: PrimaryAction {
        if awaitsChoice { return .rest }
        if restUntil == nil, setStartedAt != nil { return .finishSet }
        return .startSet
    }

    /// The next set as VoiceOver says it (#1035): « Presse à cuisses, série 3 »,
    /// or « Série 3 » without an exercise.
    public var spokenNextSet: String {
        let number = sets + 1
        guard let exerciseName else { return kitText("Série \(number)") }
        return kitText("\(exerciseName), série \(number)")
    }
}

/// One exercise of the summary (#997): « Presse à cuisses », « 10·10·8 × 90 kg ».
nonisolated public struct StrengthRecapLine: Equatable, Sendable {
    public var name: String
    public var sets: String
    public var spoken: String

    public init(name: String, sets: String, spoken: String) {
        self.name = name
        self.sets = sets
        self.spoken = spoken
    }
}

/// What the screen shows of an interval plan (#880).
nonisolated public struct IntervalStatus: Equatable, Sendable {
    /// The step under way; `nil` once the plan is done.
    public var step: IntervalStep?
    public var stepIndex: Int
    public var repeats: Int
    public var remaining: IntervalProgress.Remaining?
    /// When a timed step ends, for a countdown the screen runs on its own;
    /// `nil` for any other step, and while paused.
    public var endsAt: Date?
    public var effortsDone: Int

    public init(
        step: IntervalStep?,
        stepIndex: Int,
        repeats: Int,
        remaining: IntervalProgress.Remaining?,
        endsAt: Date?,
        effortsDone: Int
    ) {
        self.step = step
        self.stepIndex = stepIndex
        self.repeats = repeats
        self.remaining = remaining
        self.endsAt = endsAt
        self.effortsDone = effortsDone
    }
}

/// A triathlon's stage, and when it began (#754).
nonisolated public struct TriathlonProgress: Equatable, Sendable {
    public var stage: TriathlonStage
    public var since: Date

    public init(stage: TriathlonStage, since: Date) {
        self.stage = stage
        self.since = since
    }
}
