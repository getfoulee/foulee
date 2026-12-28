import FouleeDomain
import Foundation

/// One setting, as a row of `PreferencesSnapshot.fields`: where it is stored,
/// how it is read and written, whether iCloud carries it and whether the
/// watch hears of it.
///
/// Everything that used to be written by hand for each setting derives from
/// its row: the read at launch and after iCloud brought a change, the write,
/// the keys iCloud carries, the bounds of a value another iPhone sent and the
/// payload's stamp.
nonisolated struct PreferenceField: Sendable {
    let keyPath: PartialKeyPath<PreferencesSnapshot> & Sendable
    let key: String
    /// What iCloud carries of it; empty for a setting that is this iPhone's.
    let cloud: [CloudField]
    /// Whether the value read when the key is absent depends on the
    /// installation: such a setting is written once the installation is
    /// known, so that its absence never has to be read again.
    let dependsOnInstallation: Bool
    /// Reads the stored value into the snapshot; an absent or unreadable one
    /// leaves the default.
    let read: @Sendable (UserDefaults, inout PreferencesSnapshot) -> Void
    let write: @Sendable (PreferencesSnapshot, SettingsKeyValueStore) -> Void
    /// Copies it onto the payload, for a setting the watch reads and no
    /// payload producer carries.
    let stampOnWatch: (@Sendable (PreferencesSnapshot, inout WatchSyncPayload) -> Void)?
    let differs: @Sendable (PreferencesSnapshot, PreferencesSnapshot) -> Bool
    /// Runs a change as a mutation of this setting, for the views that read it.
    let notify: @MainActor @Sendable (UserPreferences, () -> Void) -> Void
}

/// How one type of value is stored under a key, and what is accepted of a
/// value another iPhone sent.
nonisolated struct PreferenceStorage<Value: Sendable>: Sendable {
    let decode: @Sendable (UserDefaults, String) -> Value?
    let encode: @Sendable (Value) -> Any
    /// The value to store for one found in iCloud: see `CloudField.accepted`.
    let accepted: @Sendable (Any) -> Any?
}

nonisolated extension PreferenceStorage where Value == Int {
    /// An integer. One from another iPhone is brought back within `bounds`,
    /// the range its control offers.
    static func integer(in bounds: ClosedRange<Int>) -> Self {
        Self(
            decode: { $0.object(forKey: $1) as? Int },
            encode: { $0 },
            accepted: { ($0 as? Int).map { min(max($0, bounds.lowerBound), bounds.upperBound) } }
        )
    }
}

nonisolated extension PreferenceStorage where Value == Bool {
    /// A switch, read as a Boolean only.
    static var boolean: Self {
        Self(
            decode: { $0.object(forKey: $1) as? Bool },
            encode: { $0 },
            accepted: { $0 as? Bool }
        )
    }

    /// A switch, read as `UserDefaults.bool(forKey:)` reads it: the settings
    /// that have always been read that way keep it.
    static var flag: Self {
        Self(
            decode: { $0.object(forKey: $1) == nil ? nil : $0.bool(forKey: $1) },
            encode: { $0 },
            accepted: { $0 as? Bool }
        )
    }
}

nonisolated extension PreferenceStorage where Value == TimeOfDay {
    /// A time of day, as its minutes since midnight. One from another iPhone
    /// must be within the day.
    static var time: Self {
        Self(
            decode: { ($0.object(forKey: $1) as? Int).map(TimeOfDay.init(rawMinutes:)) },
            encode: { $0.rawMinutes },
            accepted: { ($0 as? Int).flatMap { TimeOfDay.minutesOfDay.contains($0) ? $0 : nil } }
        )
    }

    /// The same, for a setting that has always fallen back to its default
    /// when the stored minutes are out of the day.
    static var timeWithinDay: Self {
        Self(
            decode: { defaults, key in
                (defaults.object(forKey: key) as? Int)
                    .flatMap { TimeOfDay.minutesOfDay.contains($0) ? TimeOfDay(rawMinutes: $0) : nil }
            },
            encode: time.encode,
            accepted: time.accepted
        )
    }
}

nonisolated private extension TimeOfDay {
    /// The minutes since midnight a time of day can be.
    static let minutesOfDay = 0..<24 * 60
}

nonisolated extension PreferenceStorage where Value == Set<Weekday> {
    /// Days of the week, as a mask of seven bits.
    static var days: Self {
        Self(
            decode: { ($0.object(forKey: $1) as? Int).map(Set<Weekday>.init(bitmask:)) },
            encode: { $0.bitmask },
            accepted: { ($0 as? Int).flatMap { (0..<1 << Weekday.allCases.count).contains($0) ? $0 : nil } }
        )
    }
}

nonisolated extension PreferenceStorage where Value == [StreakPause] {
    /// The pauses, one text each. One this build cannot read is skipped, and
    /// another iPhone sends no more than a year can hold.
    static var pauses: Self {
        Self(
            decode: { $0.stringArray(forKey: $1)?.compactMap(StreakPause.init(text:)) },
            encode: { $0.map(\.text) },
            accepted: { ($0 as? [String])?.suffix(400).compactMap(StreakPause.init(text:)).map(\.text) }
        )
    }
}

nonisolated extension PreferenceStorage where Value == CalendarDay? {
    /// A day, or an empty text for none: iCloud always holds a value.
    static var day: Self {
        Self(
            decode: { $0.string(forKey: $1).map(CalendarDay.init(text:)) },
            encode: { $0?.text ?? "" },
            accepted: { ($0 as? String).flatMap { $0.isEmpty ? $0 : CalendarDay(text: $0)?.text } }
        )
    }
}

nonisolated extension PreferenceStorage where Value: RawRepresentable, Value.RawValue == String {
    /// One of a list of choices, as its name. A name this build does not
    /// know is ignored.
    static var choice: Self {
        Self(
            decode: { $0.string(forKey: $1).flatMap(Value.init(rawValue:)) },
            encode: { $0.rawValue },
            accepted: { ($0 as? String).flatMap(Value.init(rawValue:))?.rawValue }
        )
    }
}

nonisolated extension PreferenceField {
    /// A setting stored under one key.
    ///
    /// - Parameter synced: whether iCloud carries it to the user's other
    ///   iPhones.
    /// - Parameter watch: where it goes in the payload, for a setting the
    ///   watch reads and no payload producer carries.
    /// - Parameter absent: the value read when the key was never written,
    ///   when it depends on whether the onboarding is over; otherwise the
    ///   default is the property's own in `PreferencesSnapshot`.
    static func field<Value: Equatable & Sendable>(
        _ keyPath: WritableKeyPath<PreferencesSnapshot, Value> & Sendable,
        _ key: String,
        _ storage: PreferenceStorage<Value>,
        synced: Bool = true,
        watch: (WritableKeyPath<WatchSyncPayload, Value> & Sendable)? = nil,
        absent: (@Sendable (_ hasCompletedOnboarding: Bool) -> Value)? = nil
    ) -> PreferenceField {
        custom(
            keyPath,
            key,
            cloud: synced ? [CloudField(key: key, accepted: storage.accepted)] : [],
            dependsOnInstallation: absent != nil,
            read: { defaults, snapshot in
                if let value = storage.decode(defaults, key) {
                    snapshot[keyPath: keyPath] = value
                } else if let absent {
                    snapshot[keyPath: keyPath] = absent(snapshot.hasCompletedOnboarding)
                }
            },
            write: { snapshot, store in store.set(storage.encode(snapshot[keyPath: keyPath]), forKey: key) },
            stampOnWatch: watch.map(Self.stamp(keyPath))
        )
    }

    private static func stamp<Value: Sendable>(
        _ keyPath: WritableKeyPath<PreferencesSnapshot, Value> & Sendable
    ) -> @Sendable (WritableKeyPath<WatchSyncPayload, Value> & Sendable)
        -> @Sendable (PreferencesSnapshot, inout WatchSyncPayload) -> Void {
        { destination in
            { snapshot, payload in payload[keyPath: destination] = snapshot[keyPath: keyPath] }
        }
    }

    /// A setting with a storage of its own.
    static func custom<Value: Equatable & Sendable>(
        _ keyPath: WritableKeyPath<PreferencesSnapshot, Value> & Sendable,
        _ key: String,
        cloud: [CloudField],
        dependsOnInstallation: Bool = false,
        read: @escaping @Sendable (UserDefaults, inout PreferencesSnapshot) -> Void,
        write: @escaping @Sendable (PreferencesSnapshot, SettingsKeyValueStore) -> Void,
        stampOnWatch: (@Sendable (PreferencesSnapshot, inout WatchSyncPayload) -> Void)? = nil
    ) -> PreferenceField {
        PreferenceField(
            keyPath: keyPath,
            key: key,
            cloud: cloud,
            dependsOnInstallation: dependsOnInstallation,
            read: read,
            write: write,
            stampOnWatch: stampOnWatch,
            differs: { $0[keyPath: keyPath] != $1[keyPath: keyPath] },
            notify: { preferences, change in
                preferences.withMutation(keyPath: \UserPreferences.[dynamicMember: keyPath], change)
            }
        )
    }
}
