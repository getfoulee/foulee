import Foundation

/// The rhythm of a strength session (#875): « Commencer la série », a set,
/// « Série terminée », a rest counted down, and the wait for the person to
/// start the next set — and so on until the session ends.
///
/// In a free session, « Série terminée » asks first: a rest, or another
/// exercise at once — two exercises done in turn rest each other (#981).
///
/// A set never starts on its own: the person may still be walking to the
/// machine when the rest ends, and a set started without them would count
/// that walk as effort.
///
/// Pure and clock-free: every call takes the time it happens at, so the
/// watch passes its injected clock and the tests pass fixed dates. `Codable`
/// so a session the watch relaunches after a crash finds its sets again.
nonisolated public struct StrengthSetTracker: Codable, Equatable, Sendable {
    /// Where the session stands.
    public enum Phase: Codable, Equatable, Sendable {
        /// Waiting since this date for « Commencer la série ».
        case ready(since: Date)
        /// A set under way since this date.
        case effort(since: Date)
        /// A set of a free session done at this date, waiting for « Repos »
        /// or « Changer d'exercice » (#981).
        case done(at: Date)
        /// A rest from `since` to `until`.
        case rest(since: Date, until: Date)
    }

    public private(set) var session: StrengthSession
    public private(set) var phase: Phase
    /// The routine guiding the sets, if any (#884).
    public private(set) var plan: RoutinePlan?
    /// What the first set is done on, chosen before the session (#949).
    public private(set) var opening: StrengthSetDetails?
    /// What the next set is done on, chosen with « Changer d'exercice » (#981).
    public private(set) var next: StrengthSetDetails?

    /// A session opened at `start`, waiting for its first set.
    public init(start: Date) {
        session = StrengthSession()
        phase = .ready(since: start)
    }

    /// A session picked up after a relaunch (#876): its sets from the
    /// segments HealthKit kept, their details lost with the app, and waiting
    /// for the next set: nothing tells whether one was under way. A rest in
    /// progress is lost too.
    public init(start: Date, restoring sets: [DateInterval]) {
        let sorted = sets.sorted { $0.start < $1.start }
        session = StrengthSession(sets: sorted.map { StrengthSet(start: $0.start, end: $0.end) })
        phase = .ready(since: sorted.last?.end ?? start)
    }

    /// The sets done so far.
    public var sets: [StrengthSet] {
        session.sets
    }

    /// What the set under way is done on: the exercise chosen with « Autre
    /// exercice » (#981), the last set's details, or before the first one,
    /// those chosen at the start (#949).
    public var carried: StrengthSetDetails? {
        next ?? sets.last.map(StrengthSetDetails.init) ?? opening
    }

    /// Names the first set before it is done (#949): « Planifier » or
    /// « Exercice libre » with a name. Ignored once a set is recorded.
    public mutating func open(with details: StrengthSetDetails) {
        guard sets.isEmpty else { return }
        opening = StrengthSetDetails(
            exercise: details.exercise,
            reps: details.reps.map { max(0, $0) },
            loadKilograms: details.loadKilograms.map { max(0, $0) }
        )
    }

    /// « Série terminée »: the set under way ends at `now` and a rest of
    /// `rest` starts. Ignored outside a set — a second tap never records an
    /// empty set.
    ///
    /// The new set takes the exercise, reps and load of the one before it,
    /// or for the first, those chosen at the start (#949): the next set is
    /// most often the same again, and #877 lets the person correct it during
    /// the rest.
    ///
    /// Under a routine (#884), the set takes the routine's target instead,
    /// and the routine's rest. Without one, the session waits for « Repos »
    /// or « Changer d'exercice » (#981).
    public mutating func finishSet(at now: Date, rest: RestDuration) {
        guard case .effort(let since) = phase else { return }
        let target = plan?.current
        recordSet(from: since, to: now)
        guard plan != nil else { return }
        plan?.advance()
        let duration = (target?.rest ?? rest).clamped.seconds
        phase = .rest(since: now, until: now.addingTimeInterval(duration))
    }

    /// The session ends at `now` (#1004): a set still under way is recorded,
    /// as « Série terminée » would, with no rest after it. Returns that set,
    /// `nil` outside a set — the last one is most often stopped this way.
    @discardableResult
    public mutating func close(at now: Date) -> StrengthSet? {
        guard case .effort(let since) = phase else { return nil }
        recordSet(from: since, to: now)
        return sets.last
    }

    /// Records the set under way, from `since` to `now`, with the routine's
    /// target or the details it carries, and waits for what comes next.
    private mutating func recordSet(from since: Date, to now: Date) {
        let previous = carried
        let target = plan?.current
        session.sets.append(
            StrengthSet(
                exercise: target?.exercise ?? previous?.exercise,
                reps: target?.reps ?? previous?.reps,
                loadKilograms: target.map(\.loadKilograms) ?? previous?.loadKilograms,
                start: since,
                end: max(now, since)
            )
        )
        next = nil
        phase = .done(at: now)
    }

    /// « Repos » (#981): the rest of `rest` counts from the end of the set,
    /// not from the tap.
    public mutating func rest(_ rest: RestDuration) {
        guard case .done(let end) = phase else { return }
        phase = .rest(since: end, until: end.addingTimeInterval(rest.clamped.seconds))
    }

    /// « Changer d'exercice » (#981): the next set is done on `exercise`, with no
    /// rest, and waits for « Commencer la série ». An exercise already done
    /// in the session takes back its last set's reps and load; otherwise
    /// `earlier`, the exercise's last set of a past session.
    ///
    /// Also while the next set waits (#994), or during a rest (#997): the
    /// exercise changes, the wait or the rest goes on.
    public mutating func switchExercise(to exercise: StrengthExerciseID?, earlier: StrengthSetDetails? = nil) {
        let phaseAfter: Phase
        switch phase {
        case .done(let end): phaseAfter = .ready(since: end)
        case .ready where plan == nil, .rest where plan == nil: phaseAfter = phase
        default: return
        }
        let inSession = sets.last { $0.exercise != nil && $0.exercise == exercise }
        next = inSession.map(StrengthSetDetails.init) ?? earlier ?? StrengthSetDetails(exercise: exercise)
        next?.exercise = exercise
        phase = phaseAfter
    }

    /// « Objectif » (#997): the reps and load aimed at for the set to come
    /// or under way, on its exercise. What is done can still differ, and is
    /// corrected after the set.
    public mutating func setTarget(reps: Int?, loadKilograms: Double?) {
        next = StrengthSetDetails(
            exercise: carried?.exercise,
            reps: reps.map { max(0, $0) },
            loadKilograms: loadKilograms.map { max(0, $0) }
        )
    }

    /// « Commencer la série »: the next set starts at `now`, ending the rest
    /// early if one is under way. Ignored during a set.
    public mutating func startSet(at now: Date) {
        switch phase {
        case .ready, .rest, .done: phase = .effort(since: now)
        case .effort: break
        }
    }

    /// « −15 s » / « +15 s » (#1362): the rest under way ends `delta` later,
    /// never more than `RestDuration.customRange.upperBound` after the set.
    /// Brought to `now` or before, the rest is over and the session waits
    /// from `now` for the next set: nothing starts on its own (ADR 0028).
    ///
    /// Returns the rest's new length, from the end of the set, for the next
    /// rests; `nil` when the rest ended or outside a rest.
    @discardableResult
    public mutating func adjustRest(by delta: TimeInterval, at now: Date) -> RestDuration? {
        guard case .rest(let since, let until) = phase, now < until else { return nil }
        let latest = max(since.addingTimeInterval(RestDuration.customRange.upperBound), until)
        let end = min(until.addingTimeInterval(delta), latest)
        guard end > now else {
            phase = .ready(since: now)
            return nil
        }
        phase = .rest(since: since, until: end)
        return RestDuration(seconds: end.timeIntervalSince(since)).clamped
    }

    /// « Passer » (#1362), or the countdown reaching zero: the rest ends at
    /// `now`, or at its planned end if that came first, and the session waits
    /// for « Commencer la série ». Ignored outside a rest.
    public mutating func endRest(at now: Date) {
        guard case .rest(_, let until) = phase else { return }
        phase = .ready(since: min(now, until))
    }

    /// Ends a rest whose countdown is over: the session waits from the rest's
    /// end, rather than from when the watch noticed, for the next set.
    /// Returns whether it did, so the watch buzzes once.
    @discardableResult
    public mutating func advance(to now: Date) -> Bool {
        guard case .rest(_, let until) = phase, now >= until else { return false }
        phase = .ready(since: until)
        return true
    }

    /// Follows `plan` from the next set on (#884).
    public mutating func follow(_ plan: RoutinePlan?) {
        self.plan = plan
    }

    /// « Passer l'exercice » (#884).
    public mutating func skipExercise() {
        plan?.skipExercise()
    }

    /// « Ajouter une série » (#884).
    public mutating func addSet() {
        plan?.addSet()
    }

    /// The seconds left in the rest at `now`, `nil` outside a rest.
    public func restRemaining(at now: Date) -> TimeInterval? {
        guard case .rest(_, let until) = phase else { return nil }
        return max(0, until.timeIntervalSince(now))
    }

    /// Fills in the last set done: what the person enters during the rest
    /// (#877). Does nothing before a first set.
    public mutating func updateLastSet(exercise: StrengthExerciseID?, reps: Int?, loadKilograms: Double?) {
        guard let last = session.sets.indices.last else { return }
        session.sets[last].exercise = exercise
        session.sets[last].reps = reps.map { max(0, $0) }
        session.sets[last].loadKilograms = loadKilograms.map { max(0, $0) }
    }
}
