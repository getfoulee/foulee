import Foundation

/// One setting iCloud carries: its key, and what a value found in iCloud
/// becomes before it is stored on this iPhone.
nonisolated public struct CloudField: Sendable {
    public let key: String
    /// The value to store for one another iPhone sent: itself, brought back
    /// within the setting's bounds, or `nil` when it cannot be this setting
    /// (another type, a choice this build does not know).
    public let accepted: @Sendable (Any) -> Any?

    public init(key: String, accepted: @escaping @Sendable (Any) -> Any?) {
        self.key = key
        self.accepted = accepted
    }
}

/// A key-value store in memory: what a set of settings stores, without
/// storing it anywhere.
nonisolated public final class DictionaryKeyValueStore: SettingsKeyValueStore {
    public private(set) var values: [String: Any]

    public init(_ values: [String: Any] = [:]) {
        self.values = values
    }

    public func object(forKey key: String) -> Any? { values[key] }
    public func set(_ value: Any?, forKey key: String) { values[key] = value }
    public func removeObject(forKey key: String) { values[key] = nil }
}

/// Keeps the user's settings the same on every iPhone of one iCloud account
/// (issue #616), one setting at a time (#1584).
///
/// A setting changed here is remembered as waiting, then sent alone: its key
/// and the stamp, never the other settings. What iCloud holds is the truth
/// for every setting that is not waiting: iCloud merges two iPhones' changes
/// key by key, and each iPhone follows the result.
///
/// A key iCloud does not hold says nothing: this iPhone keeps its own value.
/// Each side therefore always writes a value, never an absence, whose meaning
/// would depend on the iPhone that reads it.
///
/// The stamp is still written with each send, for an iPhone on a build that
/// compares whole sets (`CloudSettingsSync`, up to v1.74.1): a newer stamp
/// makes it read what changed.
///
/// **Beside an iPhone on such a build** (#1720). It writes its whole set and
/// the stamp, never `sentAtKey`: when the two differ in iCloud, it wrote the
/// stamp last, and its set is read by its own rule, the newer set wins whole.
/// - Older than this iPhone's stamp, its set arrived late: none of it is
///   read, and this iPhone's set goes back up whole under a later stamp,
///   which that build reads in turn.
/// - Newer and without a single setting, it is that build's « Réinitialiser »,
///   which removes the keys: they are removed here too.
/// - Newer otherwise, its keys are read like any other's, and one it does
///   not hold still says nothing.
nonisolated public enum CloudFieldSync {
    /// The keys changed on this iPhone and not sent yet. Local, never synced.
    public static let pendingKey = "preferences.pendingCloudKeys"

    /// The stamp of the last send made one key at a time, written to iCloud
    /// beside the stamp and never read by a build that moves whole sets.
    public static let sentAtKey = "preferences.fieldsSentAt"

    /// A setting was changed on this iPhone: its key waits for the next
    /// `reconcile` that may send.
    public static func markChanged(_ keys: [String], in local: SettingsKeyValueStore) {
        let waiting = pending(in: local)
        let added = keys.filter { !waiting.contains($0) }
        guard !added.isEmpty else { return }
        local.set(waiting + added, forKey: pendingKey)
    }

    static func pending(in local: SettingsKeyValueStore) -> [String] {
        local.object(forKey: pendingKey) as? [String] ?? []
    }

    /// Brings in what the other iPhones changed, then sends what changed
    /// here: at launch, each time iCloud reports a change, and once a change
    /// made here has settled.
    ///
    /// - Parameter resolved: the value of every field as this iPhone reads
    ///   it, defaults included: what is sent.
    /// - Parameter now: the time what is sent is stamped with, or `nil` when
    ///   this iPhone may not write to iCloud yet. It may not until the
    ///   onboarding is over: a new install's untouched defaults must not
    ///   cover a set iCloud has not downloaded yet. What was chosen meanwhile
    ///   keeps waiting.
    public static func reconcile(
        _ fields: [CloudField],
        local: SettingsKeyValueStore,
        cloud: SettingsKeyValueStore,
        resolved: [String: Any],
        sendingAt now: Date?
    ) -> CloudSettingsSync.Outcome {
        let stamp = CloudSettingsSync.modifiedAtKey
        let waiting = pending(in: local)
        guard let cloudStamp = cloud.object(forKey: stamp) as? Double else {
            // Nothing in iCloud yet: the whole set fills it. Never changed
            // here, it carries the oldest stamp, so any real change beats it.
            guard let now else { return .unchanged }
            let seedStamp = waiting.isEmpty ? local.object(forKey: stamp) as? Double ?? 0 : now.timeIntervalSince1970
            send(fields.map(\.key), resolved: resolved, local: local, cloud: cloud, stamp: (stamp, seedStamp))
            return .pushed
        }
        let localStamp = local.object(forKey: stamp) as? Double
        let wholeSet = cloud.object(forKey: sentAtKey) as? Double != cloudStamp
        if wholeSet, let localStamp, cloudStamp < localStamp {
            guard let now else { return .unchanged }
            let sentStamp = max(now.timeIntervalSince1970, localStamp + 1)
            send(fields.map(\.key), resolved: resolved, local: local, cloud: cloud, stamp: (stamp, sentStamp))
            return .pushed
        }
        var pulled = false
        if wholeSet, cloudStamp > localStamp ?? -.infinity, fields.allSatisfy({ cloud.object(forKey: $0.key) == nil }) {
            for field in fields where !waiting.contains(field.key) && local.object(forKey: field.key) != nil {
                local.removeObject(forKey: field.key)
                pulled = true
            }
        }
        for field in fields where !waiting.contains(field.key) {
            guard let value = cloud.object(forKey: field.key), let accepted = field.accepted(value) else { continue }
            guard !isSame(local.object(forKey: field.key), accepted) else { continue }
            local.set(accepted, forKey: field.key)
            pulled = true
        }
        if localStamp != cloudStamp { local.set(cloudStamp, forKey: stamp) }
        guard let now, !waiting.isEmpty else { return pulled ? .pulled : .unchanged }
        // Later than the stamp in iCloud whatever this iPhone's clock says.
        let sentStamp = max(now.timeIntervalSince1970, cloudStamp + 1)
        let known = Set(fields.map(\.key))
        send(waiting.filter(known.contains), resolved: resolved, local: local, cloud: cloud, stamp: (stamp, sentStamp))
        return pulled ? .pulled : .pushed
    }

    /// Brings every setting back to a new install's, here and on the other
    /// iPhones (issue #618): the keys are removed here, and `resolved`, a new
    /// install's values, goes up whole, so every iPhone reads the same ones.
    public static func reset(
        _ fields: [CloudField],
        local: SettingsKeyValueStore,
        cloud: SettingsKeyValueStore,
        resolved: [String: Any],
        now: Date
    ) {
        let stamp = CloudSettingsSync.modifiedAtKey
        for field in fields { local.removeObject(forKey: field.key) }
        let cloudStamp = cloud.object(forKey: stamp) as? Double ?? 0
        let sentStamp = max(now.timeIntervalSince1970, cloudStamp + 1)
        send(fields.map(\.key), resolved: resolved, local: local, cloud: cloud, stamp: (stamp, sentStamp))
    }

    private static func send(
        _ keys: [String],
        resolved: [String: Any],
        local: SettingsKeyValueStore,
        cloud: SettingsKeyValueStore,
        stamp: (key: String, value: Double)
    ) {
        for key in keys {
            guard let value = resolved[key] else { continue }
            cloud.set(value, forKey: key)
        }
        cloud.set(stamp.value, forKey: stamp.key)
        cloud.set(stamp.value, forKey: sentAtKey)
        local.set(stamp.value, forKey: stamp.key)
        local.removeObject(forKey: pendingKey)
    }

    /// Whether two property-list values are the same one.
    private static func isSame(_ stored: Any?, _ other: Any) -> Bool {
        guard let stored = stored as? NSObject, let other = other as? NSObject else { return false }
        return stored == other
    }
}
