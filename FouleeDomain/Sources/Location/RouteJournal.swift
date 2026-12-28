import Foundation

/// An outing's fixes, written to a file as they come (#1015, #1572), so an
/// outing picked up after a crash keeps the route covered before it. Both
/// devices keep whole locations, which Santé wants (`LocationFix`).
///
/// One file per outing in the app's own container: nothing leaves the
/// device, no other process reads it. One fix per line, appended. Cleared
/// when an outing starts afresh or is put away.
nonisolated public struct RouteJournal<Fix: Codable & Sendable>: Sendable {
    public let directory: URL

    public init(directory: URL) {
        self.directory = directory
    }

    func file(of outing: UUID) -> URL {
        directory.appending(path: "\(outing.uuidString).jsonl")
    }

    /// How many fixes the watch writes at once (#1481): one opening of the
    /// file every ten seconds or so rather than every fix. A crash loses at
    /// most these few from the journal; the route on screen keeps them.
    public static var batchSize: Int { 5 }

    /// Adds `fixes` to the outing's file, off the main actor (#1481).
    @concurrent
    public func write(_ fixes: [Fix], to outing: UUID) async {
        append(fixes, to: outing)
    }

    /// Adds `fixes` to the outing's file, in one write. A write that fails
    /// costs those fixes after a crash only, logged; the route on screen
    /// keeps them.
    public func append(_ fixes: [Fix], to outing: UUID) {
        guard !fixes.isEmpty else { return }
        do {
            let encoder = JSONEncoder()
            var line = Data()
            for fix in fixes {
                line.append(try encoder.encode(fix))
                line.append(0x0A)
            }
            let url = file(of: outing)
            guard let handle = try? FileHandle(forWritingTo: url) else {
                try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
                try line.write(to: url, options: .completeFileProtectionUntilFirstUserAuthentication)
                return
            }
            defer { try? handle.close() }
            try handle.seekToEnd()
            try handle.write(contentsOf: line)
        } catch {
            FouleeLog.route.error("tracé non gardé pour une reprise : \(error.localizedDescription, privacy: .public)")
        }
    }

    /// The fixes kept for `outing`, oldest first; none without a file. A
    /// line cut short by the crash is skipped.
    public func fixes(of outing: UUID) -> [Fix] {
        Self.fixes(in: file(of: outing))
    }

    static func fixes(in file: URL) -> [Fix] {
        guard let data = try? Data(contentsOf: file) else { return [] }
        let decoder = JSONDecoder()
        return data.split(separator: 0x0A).compactMap { try? decoder.decode(Fix.self, from: Data($0)) }
    }

    /// Forgets every outing's fixes.
    public func clear() {
        try? FileManager.default.removeItem(at: directory)
    }
}
