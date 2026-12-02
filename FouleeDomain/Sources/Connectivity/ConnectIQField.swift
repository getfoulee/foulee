import Foundation

/// Tolerant readers for the fields of a Connect IQ message, shared by every
/// decoder of the watch's messages (ADR 0009, D6).
///
/// The message crosses a BLE link from a device the app doesn't control, so
/// none of these traps or throws: a value they can't make sense of is nil, and
/// each decoder decides whether that rejects the message or defaults the field.
nonisolated enum ConnectIQField {
    /// `NSNumber`-only on purpose: a numeric-looking `NSString` is a watch-side
    /// bug, and silently coercing it would hide it.
    static func finiteDouble(_ value: Any?) -> Double? {
        guard let number = value as? NSNumber else { return nil }
        let double = number.doubleValue
        return double.isFinite ? double : nil
    }

    static func integer(_ value: Any?) -> Int? {
        guard let double = finiteDouble(value) else { return nil }
        // Saturate instead of trapping: `Int(_: Double)` crashes out of range,
        // and a corrupt payload must never take the app down.
        if double >= Double(Int.max) { return Int.max }
        if double <= Double(Int.min) { return Int.min }
        return Int(double.rounded())
    }

    static func positiveDate(_ value: Any?) -> Date? {
        guard let seconds = finiteDouble(value), seconds > 0 else { return nil }
        return Date(timeIntervalSince1970: seconds)
    }

    /// How far ahead of the phone's clock a watch's clock may run: a date
    /// past `now` plus this is not one the watch lived (#776).
    static let clockSkew: TimeInterval = 5 * 60

    /// `positiveDate`, and no earlier than `oldest` nor later than `now` plus
    /// the clock skew. A date far in the future never leaves a history window,
    /// and one far in the past stretches every hour-by-hour walk over it.
    static func date(_ value: Any?, notBefore oldest: Date, now: Date) -> Date? {
        guard let date = positiveDate(value),
              date >= oldest,
              date <= now.addingTimeInterval(clockSkew) else { return nil }
        return date
    }

    /// A counter: missing or non-numeric is 0, negative is clamped to 0.
    static func nonNegative(_ value: Any?) -> Int {
        max(0, integer(value) ?? 0)
    }

    /// A 0-or-1 flag: anything but a non-zero number is false.
    static func flag(_ value: Any?) -> Bool {
        (integer(value) ?? 0) != 0
    }

    /// The schema versions of the session messages this build reads (#748):
    /// 1 names the sport, 2 states Garmin's own `sport` and `subSport`.
    static let sessionVersions = 1...2

    /// The schema version of a session message, `nil` for one this build
    /// cannot read, which is then dropped whole.
    static func sessionVersion(_ value: Any?) -> Int? {
        integer(value).flatMap { sessionVersions.contains($0) ? $0 : nil }
    }

    /// The session's sport, as `version` states it: an unknown one is walking,
    /// the phone's own default.
    ///
    /// - 1: `sport` is the sport's name, `"walking"` or `"running"`;
    /// - 2: `sport` and `subSport` are Connect IQ's numbers (`GarminSport`).
    static func activity(in fields: [AnyHashable: Any], version: Int) -> SessionActivity {
        let sport: SportID? = if version == 1 {
            (fields["sport"] as? String).flatMap(SportID.init(rawValue:))
        } else {
            integer(fields["sport"]).flatMap { sport in
                SportID(garmin: GarminSport(sport: sport, subSport: integer(fields["subSport"]) ?? GarminSport.genericSubSport))
            }
        }
        return sport.flatMap(SessionActivity.init(sport:)) ?? .walking
    }
}
