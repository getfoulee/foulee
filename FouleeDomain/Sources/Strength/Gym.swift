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
