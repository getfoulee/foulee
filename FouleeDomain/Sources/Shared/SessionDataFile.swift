import CryptoKit
import Foundation

/// Where the iPhone keeps its session data (#1600): the sets and loads, the
/// deletion ledger, the Garmin outings waiting for Santé. One file per value
/// in `directory`, a folder of the app's own container, written with
/// `FileProtection`'s class so a write with the screen locked succeeds.
///
/// `legacy` is the `UserDefaults` these values lived in up to v1.74.1, each
/// under a key that keeps its name and its meaning: see `SessionDataFile`.
///
/// Sendable by hand: `UserDefaults` is safe from any thread, which the
/// protocol it is seen through does not say.
nonisolated public struct SessionDataStorage: @unchecked Sendable {
    public let legacy: any SettingsKeyValueStore
    public let directory: URL
    var access = FileAccess.protected

    public init(legacy: any SettingsKeyValueStore, directory: URL) {
        self.legacy = legacy
        self.directory = directory
    }

    /// The value kept in the file `name`, and before v1.75 under `legacyKey`.
    /// `merging` says what is kept when an older version wrote the key again
    /// after the file: the key's value by default.
    public func file<Value: Codable>(
        _ name: String,
        legacyKey: String,
        merging: @escaping @Sendable (_ newer: Value, _ file: Value) -> Value = { newer, _ in newer }
    ) -> SessionDataFile<Value> {
        SessionDataFile(url: directory.appending(path: name), legacyKey: legacyKey, legacy: legacy, merging: merging, access: access)
    }
}

/// How the files are reached: the real ones, or a test's that fail.
///
/// `read` gives `nil` for a file that does not exist, and throws for one
/// that exists and cannot be read (before the first unlock after a restart,
/// say): the two are never taken for each other, since "nothing stored" is
/// what a caller writes over.
nonisolated struct FileAccess: Sendable {
    var read: @Sendable (URL) throws -> Data?
    var write: @Sendable (Data, URL) throws -> Void
    var remove: @Sendable (URL) -> Void

    static let protected = FileAccess(
        read: { url in
            do {
                return try Data(contentsOf: url)
            } catch CocoaError.fileReadNoSuchFile {
                return nil
            }
        },
        write: { try FileProtection.write($0, to: $1) },
        remove: { try? FileManager.default.removeItem(at: $0) }
    )
}

/// One value of the session data: a JSON file, holding the bytes its
/// `UserDefaults` key held up to v1.74.1.
///
/// **The value is in one place at a time.** While the old key exists, the
/// value is the key's and is read and written there, as v1.74.1 did; once
/// the key is gone, the value is the file's. Every access first tries to
/// bring the key's value over:
///
/// 1. a value that does not decode stays under its key, untouched;
/// 2. the file is written, read back and compared byte for byte;
/// 3. the SHA-256 of the value brought over is written beside the file
///    (`<name>.migrated`);
/// 4. only then is the key removed.
///
/// A step that fails leaves the key where it is, and the next access tries
/// again. A file that exists and cannot be read stops everything: the read
/// throws, and nothing is written, to the file or to the key, since what
/// would be written was made without the file's value. The write is atomic, so a kill leaves either no file, or a file
/// equal to the key, which is step 2 already done.
///
/// **A key found beside a file.** This version removes the key before it
/// writes anything else to the file. A key equal to the file, or whose
/// digest is the one of step 3, is therefore a removal the system had not
/// saved yet: the file is at least as new and wins. Any other key was
/// written later, by an older version installed again: it is newer, and is
/// brought over in its turn, through `merging`.
///
/// Not safe to call from two threads at once: each store calls it behind
/// its own lock.
nonisolated public struct SessionDataFile<Value: Codable>: @unchecked Sendable {
    public let url: URL
    let legacyKey: String
    let legacy: any SettingsKeyValueStore
    let merging: @Sendable (_ newer: Value, _ file: Value) -> Value
    let access: FileAccess

    private struct ReadBackDiffers: Error {}

    /// Whether the value is the file's alone: no old key is left. Only this
    /// process writes the file, so what it last read or wrote is still there.
    public var isSettled: Bool {
        legacy.object(forKey: legacyKey) == nil
    }

    /// The stored bytes; `nil` when nothing was ever kept. Throws when the
    /// file is there and cannot be read: the caller then knows nothing of
    /// what is stored, and must neither keep an answer nor write one.
    public func data() throws -> Data? {
        try bringOver()
        return try legacyData ?? access.read(url)
    }

    /// The stored value; `nil` when there is none or it does not decode.
    /// Throws as `data()` does.
    public func value() throws -> Value? {
        try data().flatMap(decode)
    }

    /// Stores `value`. A write that fails is logged, and the value before it
    /// stays; so it does when the file cannot be read.
    public func write(_ value: Value) {
        guard let data = try? JSONEncoder().encode(value) else { return }
        guard (try? bringOver()) != nil else {
            return FouleeLog.session.error("données de séance illisibles, rien n'est écrit")
        }
        guard legacyData == nil else { return legacy.set(data, forKey: legacyKey) }
        do {
            try access.write(data, url)
        } catch {
            FouleeLog.session.error("données de séance non écrites : \(error.localizedDescription, privacy: .public)")
        }
    }

    private var legacyData: Data? {
        legacy.object(forKey: legacyKey) as? Data
    }

    private var marker: URL {
        url.appendingPathExtension("migrated")
    }

    private func decode(_ data: Data) -> Value? {
        try? JSONStorage.decode(Value.self, from: data)
    }

    private func digest(_ data: Data) -> Data {
        Data(SHA256.hash(data: data))
    }

    private func bringOver() throws {
        guard let old = legacyData else { return }
        let current = try access.read(url)
        let broughtOver = try access.read(marker) == digest(old)
        if let current, current == old || broughtOver {
            if !broughtOver, (try? access.write(digest(old), marker)) == nil { return }
            legacy.removeObject(forKey: legacyKey)
            return
        }
        guard let newer = decode(old) else {
            FouleeLog.session.error("données de séance illisibles sous leur ancienne clé, laissées en place")
            return
        }
        var data = old
        if let kept = current.flatMap(decode) {
            guard let merged = try? JSONEncoder().encode(merging(newer, kept)) else { return }
            data = merged
        }
        do {
            try access.write(data, url)
            guard try access.read(url) == data else { throw ReadBackDiffers() }
            try access.write(digest(old), marker)
        } catch {
            // The file goes back to what it was: the key is still the value.
            if let current {
                try? access.write(current, url)
            } else {
                access.remove(url)
            }
            FouleeLog.session.error("données de séance non déplacées : \(error.localizedDescription, privacy: .public)")
            return
        }
        legacy.removeObject(forKey: legacyKey)
    }
}
