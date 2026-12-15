import Foundation

/// The one way Foulée keeps a value as JSON in `UserDefaults` or in iCloud's
/// key-value store (#790): the Garmin stores, the merges, the session
/// register, the widget snapshot, the watch's payload, plans and
/// complications all read and write through these methods rather than each
/// with its own encoder.
///
/// Plain `JSONEncoder` and `JSONDecoder`, as every store used before: what is
/// already stored on a device reads back unchanged.
nonisolated public extension SettingsKeyValueStore {
    /// The value stored under `key`, or `nil` when there is none or it no
    /// longer decodes.
    func decoded<Value: Decodable>(_ type: Value.Type = Value.self, forKey key: String) -> Value? {
        (object(forKey: key) as? Data).flatMap { try? JSONStorage.decode(type, from: $0) }
    }

    /// Stores `value` under `key`, or removes the key for `nil`; a value that
    /// does not encode leaves the key as it was.
    func setEncoded(_ value: (some Encodable)?, forKey key: String) {
        guard let value else { return removeObject(forKey: key) }
        guard let data = try? JSONEncoder().encode(value) else { return }
        set(data, forKey: key)
    }
}

/// The decoder behind `decoded(_:forKey:)`, for a caller that must tell an
/// unreadable value from a missing one (`SessionDetailStore`).
nonisolated public enum JSONStorage {
    public static func decode<Value: Decodable>(_ type: Value.Type, from data: Data) throws -> Value {
        try JSONDecoder().decode(type, from: data)
    }
}
