import Foundation

/// An exercise a set is done on, by a stable identifier (#875).
///
/// The identifier is what is stored and sent between the watch and the
/// iPhone: the name the catalogue shows may change, the identifier never does
/// (#878). Custom exercises get a generated one.
nonisolated public struct StrengthExerciseID: RawRepresentable, Codable, Hashable, Sendable {
    public var rawValue: String

    public init(rawValue: String) {
        self.rawValue = rawValue
    }
}

/// One set of a strength session (#875): when it was done and, when the
/// person said so, on which exercise, how many reps and under which load.
///
/// Every detail but the times is optional: a set nobody filled in stays a
/// timed set, never a guessed one.
nonisolated public struct StrengthSet: Codable, Equatable, Hashable, Sendable {
    public var exercise: StrengthExerciseID?
    public var reps: Int?
    /// The load lifted, in kilograms; `nil` for a set at body weight or
    /// one with no load entered.
    public var loadKilograms: Double?
    public var start: Date
    public var end: Date

    public init(
        exercise: StrengthExerciseID? = nil,
        reps: Int? = nil,
        loadKilograms: Double? = nil,
        start: Date,
        end: Date
    ) {
        self.exercise = exercise
        self.reps = reps
        self.loadKilograms = loadKilograms
        self.start = start
        self.end = end
    }

    public var duration: TimeInterval {
        end.timeIntervalSince(start)
    }
}

/// The sets of one strength session, as the watch keeps them and sends them
/// to the iPhone (#875).
///
/// Versioned: routines (#883) will add what was planned beside what was
/// done, and a payload an older app wrote must still decode.
nonisolated public struct StrengthSession: Codable, Equatable, Sendable {
    /// The format this build writes.
    public static let currentVersion = 1

    public var version: Int
    public var sets: [StrengthSet]

    public init(sets: [StrengthSet] = []) {
        version = Self.currentVersion
        self.sets = sets
    }

    /// Whether this build knows the format the sets were written in.
    var isReadable: Bool {
        version <= Self.currentVersion
    }
}

/// How long the watch counts down between two sets (#875).
nonisolated public struct RestDuration: Codable, Equatable, Hashable, Sendable {
    public var seconds: TimeInterval

    public init(seconds: TimeInterval) {
        self.seconds = seconds
    }

    /// One minute to three: the rests most taken, three for heavy lifts.
    public static let presets = [60.0, 90.0, 120.0, 180.0].map(RestDuration.init(seconds:))
    /// Any other rest, chosen by steps of `customStep`.
    public static let customRange: ClosedRange<TimeInterval> = 15...600
    public static let customStep: TimeInterval = 15
    /// Before a first session: a minute and a half.
    public static let standard = RestDuration(seconds: 90)

    /// The presets, and `current` among them in order when it is not one:
    /// a rest lengthened or shortened during a session (#1362) stays
    /// chosen in the list.
    public static func choices(including current: RestDuration) -> [RestDuration] {
        let current = current.clamped
        guard !presets.contains(current) else { return presets }
        return (presets + [current]).sorted { $0.seconds < $1.seconds }
    }

    /// The duration clamped to `customRange` and rounded to `customStep`, so
    /// a stored or received value never sets an absurd rest.
    public var clamped: RestDuration {
        let stepped = (seconds / Self.customStep).rounded() * Self.customStep
        return RestDuration(seconds: min(max(stepped, Self.customRange.lowerBound), Self.customRange.upperBound))
    }

    /// « 45 s », « 1 min », « 1 min 30 ».
    public func label(locale: Locale = .app) -> String {
        shortDurationText(seconds: clamped.seconds, locale: locale)
    }
}

/// « 45 s », « 1 min », « 1 min 30 », then « 1 h 05 »: a rest or an interval
/// as the wrist writes it (#876, #880).
nonisolated public func shortDurationText(seconds: TimeInterval, locale: Locale = .app) -> String {
    let total = max(0, Int(seconds.rounded()))
    guard total < 3_600 else { return durationText(minutes: total / 60, locale: locale) }
    guard locale.language.languageCode == .french else {
        return Duration.seconds(total).formatted(.units(allowed: [.minutes, .seconds], width: .abbreviated).locale(locale))
    }
    let minutes = total / 60, rest = total % 60
    guard minutes > 0 else { return "\(rest)\u{00A0}s" }
    return rest == 0 ? "\(minutes)\u{00A0}min" : String(format: "%d\u{00A0}min %02d", minutes, rest)
}

/// Where the watch keeps the rest last chosen, so the next session starts on
/// it (#876).
nonisolated public enum RestDurationPreference {
    public static let key = "preferences.strengthRestSeconds"

    public static func read(from store: SettingsKeyValueStore) -> RestDuration {
        guard let seconds = store.object(forKey: key) as? Double else { return .standard }
        return RestDuration(seconds: seconds).clamped
    }

    public static func write(_ rest: RestDuration, to store: SettingsKeyValueStore) {
        store.set(rest.clamped.seconds, forKey: key)
    }
}
