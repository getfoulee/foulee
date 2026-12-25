import Foundation

/// One step of an interval plan as it was done (#881).
nonisolated public struct IntervalStepRecord: Codable, Equatable, Sendable {
    public var kind: IntervalStep.Kind
    public var repetition: Int?
    public var start: Date
    public var end: Date
    /// The distance covered, for a sport that measures one.
    public var distanceMeters: Double?

    public init(kind: IntervalStep.Kind, repetition: Int?, start: Date, end: Date, distanceMeters: Double?) {
        self.kind = kind
        self.repetition = repetition
        self.start = start
        self.end = end
        self.distanceMeters = distanceMeters
    }

    public var duration: TimeInterval {
        end.timeIntervalSince(start)
    }
}

/// What Santé cannot keep of a session (#881): its sets, with their
/// exercise, reps and load, or the steps of its interval plan. The watch
/// sends it to the iPhone when the session is saved; the iPhone keeps it on
/// the device, tied to the workout by its outing leg (#316).
nonisolated public struct SessionDetail: Codable, Equatable, Identifiable, Sendable {
    public static let currentVersion = 1

    public var version: Int
    public var outingID: UUID
    public var legIndex: Int
    public var start: Date
    public var strength: StrengthSession?
    public var intervals: [IntervalStepRecord]?
    /// The names of the person's own exercises: the iPhone does not know
    /// them otherwise.
    public var exerciseNames: [StrengthExerciseID: String]

    public init(
        leg: OutingLeg,
        start: Date,
        strength: StrengthSession? = nil,
        intervals: [IntervalStepRecord]? = nil,
        exerciseNames: [StrengthExerciseID: String] = [:]
    ) {
        version = Self.currentVersion
        outingID = leg.outingID
        legIndex = leg.index
        self.start = start
        self.strength = strength
        self.intervals = intervals
        self.exerciseNames = exerciseNames
    }

    public var leg: OutingLeg {
        OutingLeg(outingID: outingID, index: legIndex)
    }

    /// One detail per leg (#882): the editor is presented by it.
    public var id: String {
        "\(outingID.uuidString)#\(legIndex)"
    }

    /// Whether there is anything to keep.
    public var isEmpty: Bool {
        (strength?.sets.isEmpty ?? true) && (intervals?.isEmpty ?? true)
    }

    /// The name of an exercise, from the catalogue or the watch's own.
    public func exerciseName(_ id: StrengthExerciseID) -> String {
        StrengthCatalog.exercise(id)?.name ?? exerciseNames[id] ?? kitText("Exercice")
    }

    static let transferKey = "sessionDetail"

    /// What the watch hands `transferUserInfo`: the JSON under one key.
    public var transferUserInfo: [String: Any] {
        guard let data = try? JSONEncoder().encode(self) else { return [:] }
        return [Self.transferKey: data]
    }

    /// The detail a user info carries; `nil` for any other user info, and
    /// for one written by a newer watch app this iPhone cannot read right.
    public init?(transferUserInfo userInfo: [String: Any]) {
        guard let data = userInfo[Self.transferKey] as? Data else { return nil }
        self.init(json: data)
    }

    /// What the watch stamps on the workout (#995): HealthKit metadata keeps
    /// strings, not data, so the JSON as text.
    public var workoutMetadata: [String: Any] {
        guard let data = try? JSONEncoder().encode(self), let text = String(data: data, encoding: .utf8) else { return [:] }
        return [FouleeWorkoutMetadata.sessionDetail: text]
    }

    /// The detail a workout carries (#995); `nil` without one, or for one a
    /// newer watch app wrote.
    public init?(workoutMetadata metadata: [String: Any]?) {
        guard let text = metadata?[FouleeWorkoutMetadata.sessionDetail] as? String else { return nil }
        self.init(json: Data(text.utf8))
    }

    /// `nil` too when the detail is of this version and its sets are of a
    /// newer one: the sets are what the detail is kept for.
    private init?(json data: Data) {
        guard let detail = try? JSONDecoder().decode(Self.self, from: data),
              detail.version <= Self.currentVersion,
              detail.strength?.isReadable ?? true else { return nil }
        self = detail
    }
}

/// The rules of the iPhone's list of session details (#881).
nonisolated public enum SessionDetails {
    /// Kept at most: years of gym sessions, a few hundred kilobytes.
    public static let limit = 1_000

    /// `detail` added once, replacing an earlier one of the same leg; the
    /// oldest dropped past `limit`.
    public static func adding(_ detail: SessionDetail, to list: [SessionDetail]) -> [SessionDetail] {
        guard !detail.isEmpty else { return list }
        let others = list.filter { $0.leg != detail.leg }
        return Array((others + [detail]).sorted { $0.start > $1.start }.prefix(limit))
    }

    /// `found` added, read back from Santé (#995), but only where `list` has
    /// no detail of the same leg: what the watch sent, or the person
    /// corrected on the iPhone, always wins.
    public static func addingMissing(_ found: [SessionDetail], to list: [SessionDetail]) -> [SessionDetail] {
        let known = Set(list.map(\.leg))
        return found.filter { !known.contains($0.leg) }.reduce(list) { adding($1, to: $0) }
    }

    /// The details of the workouts of an outing, first leg first.
    public static func details(of legs: [OutingLeg], in list: [SessionDetail]) -> [SessionDetail] {
        legs.compactMap { leg in list.first { $0.leg == leg } }
    }
}

/// Sets of one exercise in a row (#881): « Développé couché 10·10·9 × 40 kg ».
nonisolated public struct StrengthExerciseBlock: Equatable, Sendable {
    public var exercise: StrengthExerciseID?
    public var sets: [StrengthSet]

    public init(exercise: StrengthExerciseID?, sets: [StrengthSet]) {
        self.exercise = exercise
        self.sets = sets
    }

    /// « 10·10·9 × 40 kg » when the load stayed, « 10 × 40 kg, 8 × 45 kg »
    /// when it moved, « 3 séries » with nothing entered.
    public func text(locale: Locale = .app) -> String {
        let loads = Set(sets.map(\.loadKilograms))
        let reps = sets.map(\.reps)
        if loads.count == 1, !reps.contains(nil) {
            let joined = reps.compactMap { $0.map(String.init) }.joined(separator: "·")
            guard let load = sets.first?.loadKilograms else { return kitText("\(joined) répét.", locale: locale) }
            return "\(joined)\u{00A0}×\u{00A0}\(loadText(kilograms: load, locale: locale))"
        }
        let entered = sets.compactMap { setText(reps: $0.reps, loadKilograms: $0.loadKilograms, locale: locale) }
        guard entered.count == sets.count else { return kitText("\(sets.count) séries", locale: locale) }
        return entered.joined(separator: ", ")
    }
}

nonisolated public extension StrengthExerciseBlock {
    /// As VoiceOver says it: « 10 répétitions à 40 kilogrammes, 9 répétitions
    /// à 40 kilogrammes ».
    func spokenText(locale: Locale = .app) -> String {
        sets.map { set in
            switch (set.reps, set.loadKilograms) {
            case (let reps?, let load?): kitText("\(reps) répétitions à \(spokenLoadText(kilograms: load, locale: locale))", locale: locale)
            case (let reps?, nil): kitText("\(reps) répétitions", locale: locale)
            case (nil, let load?): spokenLoadText(kilograms: load, locale: locale)
            case (nil, nil): kitText("série sans détail", locale: locale)
            }
        }
        .joined(separator: ", ")
    }
}

nonisolated public extension StrengthSession {
    /// The sets grouped by exercise, in the order done: a new block each
    /// time the exercise changes.
    var blocks: [StrengthExerciseBlock] {
        sets.reduce(into: []) { blocks, set in
            if let last = blocks.indices.last, blocks[last].exercise == set.exercise {
                blocks[last].sets.append(set)
            } else {
                blocks.append(StrengthExerciseBlock(exercise: set.exercise, sets: [set]))
            }
        }
    }
}
