import Foundation

/// A gym and the empty weight of its bars and machines (#982): the leg press
/// sled at 50 kg here, the Smith bar at 15 kg there. The watch adds the
/// plates entered to it, and records the total (#984).
nonisolated public struct Gym: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var name: String
    /// Kilograms by exercise identifier: a `String` key, so it encodes as a
    /// JSON object.
    private var emptyWeights: [String: Double]

    public init(id: UUID = UUID(), name: String, emptyWeights: [StrengthExerciseID: Double] = [:]) {
        self.id = id
        self.name = name
        self.emptyWeights = [:]
        for (exercise, kilograms) in emptyWeights { setEmptyWeight(kilograms, for: exercise) }
    }

    /// What the bar or the machine of `exercise` weighs empty here; `nil`
    /// when the gym does not say.
    public func emptyWeight(of exercise: StrengthExerciseID) -> Double? {
        emptyWeights[exercise.rawValue]
    }

    /// Sets the empty weight of `exercise`, kept within what a set can load;
    /// `nil` or zero removes it.
    public mutating func setEmptyWeight(_ kilograms: Double?, for exercise: StrengthExerciseID) {
        let clamped = kilograms.map { min(max($0, 0), StrengthEntry.loadRange.upperBound) }
        emptyWeights[exercise.rawValue] = clamped.flatMap { $0 > 0 ? $0 : nil }
    }

    /// The exercises with an empty weight, in the catalogue's order, then
    /// the others (custom exercises) by identifier.
    public var exercisesWithEmptyWeight: [StrengthExerciseID] {
        let order = Dictionary(uniqueKeysWithValues: StrengthCatalog.all.enumerated().map { ($1.id.rawValue, $0) })
        return emptyWeights.keys
            .sorted { (order[$0] ?? .max, $0) < (order[$1] ?? .max, $1) }
            .map(StrengthExerciseID.init(rawValue:))
    }
}

/// Every gym, as the iPhone keeps them and the watch receives them (#982).
nonisolated public struct GymBook: WatchItemBook, Equatable {
    public static let currentVersion = 1
    public static let transferKey = "gyms"
    public static let storageKey = "gyms.book"

    public var version: Int
    public var updatedAt: Date
    public var gyms: [Gym]

    public init(updatedAt: Date, gyms: [Gym]) {
        version = Self.currentVersion
        self.updatedAt = updatedAt
        self.gyms = gyms
    }

    public var items: [Gym] {
        gyms
    }

    public init(updatedAt: Date, items: [Gym]) {
        self.init(updatedAt: updatedAt, gyms: items)
    }

    public func gym(_ id: UUID?) -> Gym? {
        gyms.first { $0.id == id }
    }
}

/// Where a device keeps its gyms (#982).
public typealias GymBookPreference = WatchBookStore<GymBook>

/// The gym the wrist counts empty weights from, chosen before a free
/// strength session and kept for the next ones, routines included (#984).
nonisolated public enum GymPreference {
    public static let key = "strength.gym"

    /// The gym chosen last, if it is still in `book`.
    public static func read(from store: SettingsKeyValueStore, in book: GymBook?) -> Gym? {
        let id = (store.object(forKey: key) as? String).flatMap(UUID.init(uuidString:))
        return book?.gym(id)
    }

    /// `nil`: no gym, loads entered whole.
    public static func write(_ id: UUID?, to store: SettingsKeyValueStore) {
        store.set(id?.uuidString, forKey: key)
    }
}

nonisolated public extension Gym {
    /// The plates added on top of the empty weight of `exercise` to reach
    /// `total` (#984): what the person reads on the machine. `nil` when the
    /// gym does not know the exercise's empty weight, or without a load.
    func plates(of exercise: StrengthExerciseID?, inTotal total: Double?) -> Double? {
        guard let exercise, let empty = emptyWeight(of: exercise), let total else { return nil }
        return max(0, total - empty)
    }
}
