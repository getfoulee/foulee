import Foundation

/// The iPhone's outing on disk (#1572): what it measured so far while it
/// runs, and the finished outing Santé has not taken yet.
///
/// Files of the app's own container, written with `FileProtection`'s class so
/// a write with the screen locked succeeds:
///
/// - `underway.json`: the outing in flight, rewritten every `writeInterval`
///   and at each pause, resume and stop. Removed once the outing is saved or
///   put away.
/// - `Route/`: its fixes, through `RouteJournal`, as on the watch.
/// - `Unsaved/`: one file per finished outing, from « Arrêter » until Santé
///   has it.
/// - `UnsavedRoute/`: the route of each of those, which Santé keeps with the
///   workout (#1046).
///
/// The watch keeps one kind of file with it (#1715), in a folder of its own
/// container:
///
/// - `UnsavedLegs/`: one file per leg a change of sport closed without
///   Santé taking its workout, until Santé has it.
///
/// Every file carries `version`. One written by another version of the app is
/// read as far as its names are known, what it lacks taking its default
/// (#1721); one of another version that still does not decode stays on disk,
/// for a version that can read it. A damaged file is removed. Neither is
/// logged with any of its figures.
nonisolated public struct OutingJournal: Sendable {
    public let directory: URL

    public init(directory: URL) {
        self.directory = directory
    }

    /// The format of the files below. A field added with a default, read by
    /// `init(from:)`, needs no new one; a field whose meaning changes takes a
    /// new name, so an outing kept by an earlier version is never misread.
    static let version = 1

    /// How often the outing under way is written: a kill loses at most this
    /// much distance, climb and route. A few hundred bytes each time, at the
    /// pace the Lock Screen is already told.
    public static let writeInterval: TimeInterval = 10

    /// A pause by hand: open while `end` is `nil`.
    public struct Pause: Codable, Equatable, Sendable {
        public var start: Date
        public var end: Date?

        public init(start: Date, end: Date? = nil) {
            self.start = start
            self.end = end
        }
    }

    /// The outing in flight, as last written.
    public struct Underway: Codable, Equatable, Sendable {
        /// Names the outing's route file.
        public var id: UUID
        /// The outing's totals at `writtenAt`; `elapsed` leaves the pauses out.
        public var session: SessionRecord
        public var pauses: [Pause] = []
        public var writtenAt: Date

        public init(id: UUID, session: SessionRecord, writtenAt: Date) {
            self.id = id
            self.session = session
            self.writtenAt = writtenAt
        }

        /// Whether this is the outing that started at `startedAt`, as
        /// HealthKit gives the date back: to the second.
        public func continues(startedAt: Date) -> Bool {
            abs(session.startedAt.timeIntervalSince(startedAt)) < 1
        }

        /// Writes down `session` at `date`, opening or closing a pause when
        /// `isPaused` says the outing changed sides.
        public mutating func note(_ session: SessionRecord, isPaused: Bool, at date: Date) {
            self.session = session
            writtenAt = date
            let isOpen = pauses.last.map { $0.end == nil } ?? false
            if isPaused, !isOpen {
                pauses.append(Pause(start: date))
            } else if !isPaused, isOpen {
                pauses[pauses.count - 1].end = date
            }
        }

        /// The outing as it stood when last written, ended there, or at the
        /// start of the pause it was left in: what is saved of an outing no
        /// session can take back. `nil` when nothing was measured yet.
        public var ended: SessionRecord? {
            guard session.elapsed >= 1 else { return nil }
            var ended = session
            ended.endedAt = pauses.last.flatMap { $0.end == nil ? $0.start : nil } ?? writtenAt
            return ended
        }
    }

    /// Whether Santé already has `record` among `workouts`: same start and
    /// same end, to the second. A save that answered after its deadline
    /// leaves the outing both in Santé and on disk.
    public static func isSaved(_ record: SessionRecord, among workouts: [WorkoutSummary]) -> Bool {
        guard let endedAt = record.endedAt else { return false }
        return workouts.contains {
            abs($0.startedAt.timeIntervalSince(record.startedAt)) < 1 && abs($0.endedAt.timeIntervalSince(endedAt)) < 1
        }
    }

    // MARK: - The outing under way

    private var underwayFile: URL { directory.appending(path: "underway.json") }

    private var route: RouteJournal<LocationFix> {
        RouteJournal(directory: directory.appending(path: "Route", directoryHint: .isDirectory))
    }

    public func keep(_ underway: Underway) {
        write(underway, to: underwayFile)
    }

    public func underway() -> Underway? {
        read(Underway.self, from: underwayFile)
    }

    /// Adds `fixes` to the route of the outing `id`.
    public func keepRoute(_ fixes: [LocationFix], of id: UUID) {
        route.append(fixes, to: id)
    }

    public func route(of id: UUID) -> [LocationFix] {
        route.fixes(of: id)
    }

    /// Forgets the outing under way and its route.
    public func forgetUnderway() {
        try? FileManager.default.removeItem(at: underwayFile)
        route.clear()
    }

    // MARK: - The outings Santé has not taken

    private var unsavedDirectory: URL { directory.appending(path: "Unsaved", directoryHint: .isDirectory) }

    private var unsavedRouteDirectory: URL { directory.appending(path: "UnsavedRoute", directoryHint: .isDirectory) }

    /// One file per start, to the millisecond: an outing kept twice is kept once.
    private func unsavedFile(startedAt: Date) -> URL {
        unsavedDirectory.appending(path: "\(Self.name(startedAt)).json")
    }

    private func unsavedRouteFile(startedAt: Date) -> URL {
        unsavedRouteDirectory.appending(path: "\(Self.name(startedAt)).jsonl")
    }

    private static func name(_ startedAt: Date) -> Int {
        Int((startedAt.timeIntervalSince1970 * 1_000).rounded())
    }

    /// Keeps `record`, with the route written under `outing`: the file is
    /// copied as it is, so the next outing clearing `Route/` leaves it.
    public func keepUnsaved(_ record: SessionRecord, routeOf outing: UUID? = nil) {
        write(record, to: unsavedFile(startedAt: record.startedAt))
        guard let outing else { return }
        let source = route.file(of: outing)
        let files = FileManager.default
        guard files.fileExists(atPath: source.path()) else { return }
        do {
            let destination = unsavedRouteFile(startedAt: record.startedAt)
            try files.createDirectory(at: unsavedRouteDirectory, withIntermediateDirectories: true)
            try? files.removeItem(at: destination)
            // A copy keeps the protection class the route was written with.
            try files.copyItem(at: source, to: destination)
        } catch {
            FouleeLog.route.error("tracé non gardé avec la sortie : \(error.localizedDescription, privacy: .public)")
        }
    }

    /// The route kept with the finished outing begun at `startedAt`; none for
    /// a sport without one. Read off the main actor: a long ride holds
    /// thousands of fixes.
    @concurrent
    public func unsavedRoute(startedAt: Date) async -> [LocationFix] {
        RouteJournal<LocationFix>.fixes(in: unsavedRouteFile(startedAt: startedAt))
    }

    /// The finished outings still to save, oldest first.
    public func unsaved() -> [SessionRecord] {
        let files = (try? FileManager.default.contentsOfDirectory(at: unsavedDirectory, includingPropertiesForKeys: nil)) ?? []
        return files.compactMap { read(SessionRecord.self, from: $0) }.sorted { $0.startedAt < $1.startedAt }
    }

    public func forgetUnsaved(startedAt: Date) {
        try? FileManager.default.removeItem(at: unsavedFile(startedAt: startedAt))
        try? FileManager.default.removeItem(at: unsavedRouteFile(startedAt: startedAt))
    }

    // MARK: - Files

    /// What every file holds: its version, then its content.
    private struct Versioned<Content: Codable>: Codable {
        var version: Int
        var content: Content
    }

    /// A write that fails costs the outing after a kill only, logged; the
    /// outing on screen goes on.
    private func write<Content: Codable>(_ content: Content, to file: URL) {
        do {
            let data = try JSONEncoder().encode(Versioned(version: Self.version, content: content))
            try FileProtection.write(data, to: file)
        } catch {
            FouleeLog.session.error("journal de la sortie non écrit : \(error.localizedDescription, privacy: .public)")
        }
    }

    /// Read in place of a content that does not decode, for its version.
    private struct Unread: Codable {}

    /// The content of `file`, whatever version wrote it; `nil` without one. A
    /// file that does not decode is removed, unless another version wrote it.
    private func read<Content: Codable>(_ type: Content.Type, from file: URL) -> Content? {
        guard let data = try? Data(contentsOf: file) else { return nil }
        let decoder = JSONDecoder()
        if let versioned = try? decoder.decode(Versioned<Content>.self, from: data) { return versioned.content }
        if let version = try? decoder.decode(Versioned<Unread>.self, from: data).version, version != Self.version {
            FouleeLog.session.error("journal de la sortie en version \(version, privacy: .public) illisible, gardé")
            return nil
        }
        FouleeLog.session.error("journal de la sortie illisible, abandonné")
        try? FileManager.default.removeItem(at: file)
        return nil
    }
}

// MARK: - The watch's legs Santé has not taken

nonisolated public extension OutingJournal {
    private var unsavedLegsDirectory: URL {
        directory.appending(path: "UnsavedLegs", directoryHint: .isDirectory)
    }

    /// One file per leg of an outing: a leg kept twice is kept once.
    private func unsavedLegFile(_ leg: OutingLeg) -> URL {
        unsavedLegsDirectory.appending(path: "\(leg.outingID.uuidString)-\(leg.index).json")
    }

    func keepUnsavedLeg(_ record: UnsavedLegRecord) {
        write(record, to: unsavedLegFile(record.leg))
    }

    /// The legs still to save, oldest first.
    func unsavedLegs() -> [UnsavedLegRecord] {
        let files = (try? FileManager.default.contentsOfDirectory(at: unsavedLegsDirectory, includingPropertiesForKeys: nil)) ?? []
        return files.compactMap { read(UnsavedLegRecord.self, from: $0) }.sorted { $0.segment.start < $1.segment.start }
    }

    func forgetUnsavedLeg(_ leg: OutingLeg) {
        try? FileManager.default.removeItem(at: unsavedLegFile(leg))
    }
}
