import Foundation

/// Edits to a list an editor shows one section per element: each names its
/// element by identity, so an edit that reaches a list the element has left
/// changes nothing instead of indexing past the end.
nonisolated public extension Array where Element: Identifiable {
    /// Writes the element over the one of the same identity. An element that
    /// left the list is not put back.
    mutating func update(_ element: Element) {
        guard let index = firstIndex(where: { $0.id == element.id }) else { return }
        self[index] = element
    }

    mutating func remove(id: Element.ID) {
        removeAll { $0.id == id }
    }

    /// Whether the element has a neighbour that many places away to trade
    /// with: the first cannot go up, the last cannot go down.
    func canMove(id: Element.ID, by offset: Int) -> Bool {
        guard let index = firstIndex(where: { $0.id == id }) else { return false }
        return offset != 0 && indices.contains(index + offset)
    }

    /// Moves the element that many places, up when negative. Out of the
    /// list's bounds, nothing moves.
    mutating func move(id: Element.ID, by offset: Int) {
        guard canMove(id: id, by: offset), let index = firstIndex(where: { $0.id == id }) else { return }
        insert(remove(at: index), at: index + offset)
    }
}

nonisolated public extension StrengthSet {
    /// The set an editor adds at the end of a session: like the last one,
    /// starting where it ended, since its real time is unknown. The first
    /// set of a session starts with it.
    static func added(after sets: [StrengthSet], sessionStart: Date) -> StrengthSet {
        guard var next = sets.last else { return StrengthSet(start: sessionStart, end: sessionStart) }
        next.start = next.end
        return next
    }
}

nonisolated public extension RoutineExercise {
    /// The exercise an editor adds at the end of a routine: the targets of
    /// the last one, or three sets of the catalogue's first exercise.
    static func added(after exercises: [RoutineExercise]) -> RoutineExercise {
        let last = exercises.last
        return RoutineExercise(
            exercise: last?.exercise ?? StrengthCatalog.all[0].id,
            sets: last?.sets ?? 3,
            reps: last?.reps ?? StrengthEntry.defaultReps,
            loadKilograms: last?.loadKilograms,
            restSeconds: last?.restSeconds ?? RestDuration.standard.seconds
        )
    }
}
