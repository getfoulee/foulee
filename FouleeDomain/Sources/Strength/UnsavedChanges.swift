import Foundation

/// What an editor would lose by closing without saving: it asks before
/// « Annuler » and refuses the swipe down only when this says so. Spaces
/// around the name are not a change.
nonisolated public extension Routine {
    func hasUnsavedChanges(since opened: Routine) -> Bool {
        content != opened.content || name.trimmedOfSpaces != opened.name.trimmedOfSpaces
    }
}

nonisolated public extension Gym {
    func hasUnsavedChanges(since opened: Gym) -> Bool {
        var named = self
        named.name = opened.name
        return named != opened || name.trimmedOfSpaces != opened.name.trimmedOfSpaces
    }
}

nonisolated private extension String {
    var trimmedOfSpaces: String { trimmingCharacters(in: .whitespaces) }
}
