import Foundation

/// The catalogue, the exercises the person created and the ones used last
/// (#878): what the wrist offers when a set is named.
nonisolated public struct StrengthExerciseLibrary: Equatable, Sendable {
    public static let customKey = "strength.customExercises"
    public static let recentKey = "strength.recentExercises"
    /// The recent exercises offered first.
    public static let recentLimit = 8
    /// A custom name is cut there: it has to fit a wrist.
    public static let nameLimit = 40

    public private(set) var custom: [CustomStrengthExercise]
    public private(set) var recentIDs: [StrengthExerciseID]

    public init(custom: [CustomStrengthExercise] = [], recentIDs: [StrengthExerciseID] = []) {
        self.custom = custom
        self.recentIDs = recentIDs
    }

    /// What `store` keeps; an unreadable value reads as empty.
    public init(from store: SettingsKeyValueStore) {
        let decoder = JSONDecoder()
        custom = (store.object(forKey: Self.customKey) as? Data)
            .flatMap { try? decoder.decode([CustomStrengthExercise].self, from: $0) } ?? []
        recentIDs = (store.object(forKey: Self.recentKey) as? [String])?
            .map(StrengthExerciseID.init(rawValue:)) ?? []
    }

    public func write(to store: SettingsKeyValueStore) {
        store.set(try? JSONEncoder().encode(custom), forKey: Self.customKey)
        store.set(recentIDs.map(\.rawValue), forKey: Self.recentKey)
    }

    /// The exercise of that identifier, from the catalogue or the person's.
    public func exercise(_ id: StrengthExerciseID) -> StrengthExercise? {
        StrengthCatalog.exercise(id) ?? custom.first { $0.id == id }.map(StrengthExercise.init(custom:))
    }

    /// The exercises used last, most recent first.
    public var recent: [StrengthExercise] {
        recentIDs.compactMap(exercise)
    }

    /// Every exercise that works `group` first or among others, the person's
    /// first, then by name.
    public func exercises(working group: StrengthMuscleGroup) -> [StrengthExercise] {
        let mine = custom.map(StrengthExercise.init(custom:)).filter { $0.muscles.contains(group) }
        let catalogue = StrengthCatalog.all.filter { $0.muscles.contains(group) }
        return mine + catalogue.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    /// Puts `id` at the head of the recent exercises.
    public mutating func use(_ id: StrengthExerciseID) {
        recentIDs.removeAll { $0 == id }
        recentIDs.insert(id, at: 0)
        recentIDs = Array(recentIDs.prefix(Self.recentLimit))
    }

    /// A new exercise named `name`, with a generated identifier; `nil` for a
    /// blank name. The same name twice gives back the first.
    @discardableResult
    public mutating func addCustom(
        named name: String,
        muscles: [StrengthMuscleGroup] = [.fullBody],
        equipment: StrengthEquipment = .other,
        id: StrengthExerciseID = StrengthExerciseID(rawValue: "custom-\(UUID().uuidString)")
    ) -> StrengthExercise? {
        let trimmed = String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(Self.nameLimit))
        guard !trimmed.isEmpty else { return nil }
        if let existing = custom.first(where: { $0.name.caseInsensitiveCompare(trimmed) == .orderedSame }) {
            return StrengthExercise(custom: existing)
        }
        let exercise = CustomStrengthExercise(id: id, name: trimmed, muscles: muscles, equipment: equipment)
        custom.append(exercise)
        return StrengthExercise(custom: exercise)
    }
}
