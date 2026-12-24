import FouleeDomain
import Foundation

/// The traces the watch sent (#727), kept on this iPhone until shared. Each is
/// one file in Application Support, named by when its outing began. The
/// newest `DetectionTrace.maximumKept` are kept, `DetectionTrace.lifetime` at
/// most: the older ones go when a trace arrives and when the list is read.
nonisolated enum DetectionTraceFiles {
    static let folder = URL.applicationSupportDirectory.appending(path: "DetectionTraces")

    /// Moves a received file in. Synchronous on purpose: WatchConnectivity
    /// deletes the file once its callback returns.
    static func keep(_ received: URL, now: Date = .now) {
        let destination = folder.appending(path: received.lastPathComponent)
        let manager = FileManager.default
        try? manager.createDirectory(at: folder, withIntermediateDirectories: true)
        try? manager.removeItem(at: destination)
        guard (try? manager.moveItem(at: received, to: destination)) != nil else {
            FouleeLog.session.error("trace reçue mais non gardée")
            return
        }
        // The move keeps the class WatchConnectivity gave the file (#714).
        if (try? FileProtection.apply(to: destination, manager: manager)) == nil {
            FouleeLog.session.error("trace gardée sans sa classe de protection")
        }
        FouleeLog.session.notice("trace reçue : \(destination.lastPathComponent, privacy: .public)")
        dropExpired(now: now)
    }

    /// The traces kept, newest first: their names begin with their date.
    static func all(now: Date = .now) -> [URL] {
        dropExpired(now: now)
        return names().sorted(by: >).map { folder.appending(path: $0) }
    }

    private static func names() -> [String] {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path(percentEncoded: false))) ?? []
        return names.filter { $0.hasSuffix(".json") }
    }

    private static func dropExpired(now: Date) {
        for name in DetectionTrace.expired(among: names(), now: now) {
            try? FileManager.default.removeItem(at: folder.appending(path: name))
        }
    }

    static func deleteAll() {
        try? FileManager.default.removeItem(at: folder)
    }
}
