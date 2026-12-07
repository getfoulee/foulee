import Foundation

/// One exercise of a strength routine (#883): its sets, the reps and load
/// aimed at, and the rest between sets.
nonisolated public struct RoutineExercise: Codable, Equatable, Hashable, Identifiable, Sendable {
    public static let setsRange: ClosedRange<Int> = 1...20

    public var id: UUID
    public var exercise: StrengthExerciseID
    public var sets: Int
    public var reps: Int
    /// `nil`: at body weight.
    public var loadKilograms: Double?
    public var restSeconds: TimeInterval

    public init(
        id: UUID = UUID(),
        exercise: StrengthExerciseID,
        sets: Int,
        reps: Int,
        loadKilograms: Double?,
        restSeconds: TimeInterval = RestDuration.standard.seconds
    ) {
        self.id = id
        self.exercise = exercise
        self.sets = min(max(sets, Self.setsRange.lowerBound), Self.setsRange.upperBound)
        self.reps = reps
        self.loadKilograms = loadKilograms
        self.restSeconds = restSeconds
    }

    /// « 4 × 10 · 40 kg ».
    public func targetText(locale: Locale = .app) -> String {
        let reps = "\(sets)\u{00A0}×\u{00A0}\(reps)"
        guard let loadKilograms else { return reps }
        return "\(reps) · \(loadText(kilograms: loadKilograms, locale: locale))"
    }
}

/// A session prepared on the iPhone and guided on the wrist (#883, #884).
nonisolated public struct Routine: Codable, Equatable, Identifiable, Sendable {
    public enum Content: Codable, Equatable, Sendable {
        case strength([RoutineExercise])
        /// An interval plan for one sport.
        case intervals(sport: SportID, plan: IntervalPlan)
    }

    public static let nameLimit = 40

    public var id: UUID
    public var name: String
    public var content: Content

    public init(id: UUID = UUID(), name: String, content: Content) {
        self.id = id
        self.name = String(name.prefix(Self.nameLimit))
        self.content = content
    }

    /// The sport the routine is recorded as.
    public var activity: SessionActivity {
        switch content {
        case .strength: .strength
        case .intervals(let sport, _): SessionActivity(sport: sport) ?? .running
        }
    }

    /// « 3 exercices », « 8 × 400 m ».
    public func summary(locale: Locale = .app) -> String {
        switch content {
        case .strength(let exercises):
            return kitText("\(exercises.count) exercices", locale: locale)
        case .intervals(_, let plan):
            return "\(plan.repeats)\u{00A0}×\u{00A0}\(plan.work.label(locale: locale))"
        }
    }
}

/// Every routine, as the iPhone keeps them and the watch receives them
/// (#883). Dated, so the watch keeps the newest whatever the order of
/// delivery.
nonisolated public struct RoutineBook: Codable, Equatable, Sendable {
    public static let currentVersion = 1

    public var version: Int
    public var updatedAt: Date
    public var routines: [Routine]

    public init(updatedAt: Date, routines: [Routine]) {
        version = Self.currentVersion
        self.updatedAt = updatedAt
        self.routines = routines
    }

    /// A first set of routines, easy to delete: a gym session for the upper
    /// body, one for the legs, and a run of 30/30.
    public static func examples(at date: Date) -> RoutineBook {
        func exercise(_ id: String, _ sets: Int, _ reps: Int, _ load: Double?) -> RoutineExercise {
            RoutineExercise(exercise: StrengthExerciseID(rawValue: id), sets: sets, reps: reps, loadKilograms: load)
        }
        return RoutineBook(updatedAt: date, routines: [
            Routine(name: kitText("Haut du corps"), content: .strength([
                exercise("bench-press", 4, 10, 40),
                exercise("lat-pulldown", 3, 12, 35),
                exercise("push-up", 3, 12, nil)
            ])),
            Routine(name: kitText("Jambes"), content: .strength([
                exercise("squat", 4, 8, 50),
                exercise("leg-curl", 3, 12, 25),
                exercise("calf-raise", 3, 15, 40)
            ])),
            Routine(name: kitText("Fractionné 30/30"), content: .intervals(
                sport: .running,
                plan: IntervalPlan(warmUp: .time(600), work: .time(30), recovery: .time(30), repeats: 10, coolDown: .time(300))
            ))
        ])
    }

    static let transferKey = "routines"

    /// What the iPhone hands `transferUserInfo`.
    public var transferUserInfo: [String: Any] {
        guard let data = try? JSONEncoder().encode(self) else { return [:] }
        return [Self.transferKey: data]
    }

    /// The book a user info carries; `nil` for any other user info, and for
    /// one written by a newer iPhone app this watch cannot read right.
    public init?(transferUserInfo userInfo: [String: Any]) {
        guard let data = userInfo[Self.transferKey] as? Data,
              let book = try? JSONDecoder().decode(Self.self, from: data),
              book.version <= Self.currentVersion else { return nil }
        self = book
    }

    /// Whether a user info carries a book: to cancel an older one still queued.
    public static func isTransfer(_ userInfo: [String: Any]) -> Bool {
        userInfo[transferKey] != nil
    }
}

/// Where a device keeps its routines (#883).
nonisolated public enum RoutineBookPreference {
    public static let key = "routines.book"

    /// What `store` keeps; `nil` before any.
    public static func read(from store: SettingsKeyValueStore) -> RoutineBook? {
        (store.object(forKey: key) as? Data).flatMap { try? JSONDecoder().decode(RoutineBook.self, from: $0) }
    }

    public static func write(_ book: RoutineBook, to store: SettingsKeyValueStore) {
        store.set(try? JSONEncoder().encode(book), forKey: key)
    }

    /// Keeps `book` unless `store` has a newer one; returns whether it did.
    @discardableResult
    public static func keep(_ book: RoutineBook, in store: SettingsKeyValueStore) -> Bool {
        if let kept = read(from: store), kept.updatedAt >= book.updatedAt { return false }
        write(book, to: store)
        return true
    }
}
