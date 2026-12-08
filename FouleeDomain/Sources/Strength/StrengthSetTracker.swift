import Foundation

/// The rhythm of a strength session (#875): a set, « Série terminée », a rest
/// counted down, the next set — and so on until the session ends.
///
/// Pure and clock-free: every call takes the time it happens at, so the
/// watch passes its injected clock and the tests pass fixed dates. `Codable`
/// so a session the watch relaunches after a crash finds its sets again.
nonisolated public struct StrengthSetTracker: Codable, Equatable, Sendable {
    /// Where the session stands.
    public enum Phase: Codable, Equatable, Sendable {
        /// A set under way since this date.
        case effort(since: Date)
        /// A rest from `since` to `until`.
        case rest(since: Date, until: Date)
    }

    public private(set) var session: StrengthSession
    public private(set) var phase: Phase
    /// The routine guiding the sets, if any (#884).
    public private(set) var plan: RoutinePlan?
    /// What the first set is done on, chosen before the session (#949).
    public private(set) var opening: StrengthSetDetails?

    /// A session whose first set starts at `start`.
    public init(start: Date) {
        session = StrengthSession()
        phase = .effort(since: start)
    }

    /// A session picked up after a relaunch (#876): its sets from the
    /// segments HealthKit kept, their details lost with the app, and the set
    /// under way since the last one ended. A rest in progress is lost too.
    public init(start: Date, restoring sets: [DateInterval]) {
        let sorted = sets.sorted { $0.start < $1.start }
        session = StrengthSession(sets: sorted.map { StrengthSet(start: $0.start, end: $0.end) })
        phase = .effort(since: sorted.last?.end ?? start)
    }

    /// The sets done so far.
    public var sets: [StrengthSet] {
        session.sets
    }

    /// What the set under way is done on: the last set's details, or before
    /// the first one, those chosen at the start (#949).
    public var carried: StrengthSetDetails? {
        sets.last.map(StrengthSetDetails.init) ?? opening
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
    /// `rest` starts. Ignored during a rest — a second tap never records an
    /// empty set.
    ///
    /// The new set takes the exercise, reps and load of the one before it,
    /// or for the first, those chosen at the start (#949): the next set is
    /// most often the same again, and #877 lets the person correct it during
    /// the rest.
    ///
    /// Under a routine (#884), the set takes the routine's target instead,
    /// and the routine's rest.
    public mutating func finishSet(at now: Date, rest: RestDuration) {
        guard case .effort(let since) = phase else { return }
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
        plan?.advance()
        let duration = (target?.rest ?? rest).clamped.seconds
        phase = .rest(since: now, until: now.addingTimeInterval(duration))
    }

    /// « Passer »: the rest ends at `now`, before its time, and the next set
    /// starts.
    public mutating func skipRest(at now: Date) {
        guard case .rest = phase else { return }
        phase = .effort(since: now)
    }

    /// Ends a rest whose countdown is over, the next set starting when the
    /// rest ended rather than when the watch noticed. Returns whether it did,
    /// so the watch buzzes once.
    @discardableResult
    public mutating func advance(to now: Date) -> Bool {
        guard case .rest(_, let until) = phase, now >= until else { return false }
        phase = .effort(since: until)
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
