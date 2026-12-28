import Foundation
import Testing
@testable import FouleeDomain

/// The iPhone's outing on disk (#1572): what a kill leaves to take back, and
/// the finished outing Santé has not taken.
@Suite("Outing journal")
struct OutingJournalTests {
    private func journal() -> OutingJournal {
        OutingJournal(directory: FileManager.default.temporaryDirectory.appending(path: "OutingJournal-\(UUID().uuidString)"))
    }

    private func forget(_ journal: OutingJournal) {
        try? FileManager.default.removeItem(at: journal.directory)
    }

    private var session: SessionRecord {
        var session = SessionRecord(
            startedAt: referenceNoon,
            elapsed: 754.5,
            steps: 1_480,
            distanceMeters: 1_212.25,
            elevationGainMeters: 18,
            activity: .hiking,
            bodyMassKg: 64.5
        )
        session.elevationLossMeters = 7.5
        return session
    }

    @Test("The outing under way is read back as it was written")
    func underwayRoundTrip() throws {
        let journal = journal()
        defer { forget(journal) }
        var underway = OutingJournal.Underway(id: UUID(), session: session, writtenAt: referenceNoon.addingTimeInterval(800))
        underway.note(session, isPaused: true, at: referenceNoon.addingTimeInterval(810))
        journal.keep(underway)

        let read = try #require(journal.underway())
        #expect(read == underway)
        #expect(read.session == session)
    }

    @Test("Each write replaces the last, and the outing put away leaves nothing")
    func underwayIsReplacedThenForgotten() throws {
        let journal = journal()
        defer { forget(journal) }
        var underway = OutingJournal.Underway(id: UUID(), session: session, writtenAt: referenceNoon)
        journal.keep(underway)
        journal.keepRoute([LocationFix(Coordinate(latitude: 48.86, longitude: 2.33))], of: underway.id)
        underway.session.distanceMeters = 2_000
        journal.keep(underway)
        #expect(try #require(journal.underway()).session.distanceMeters == 2_000)

        journal.forgetUnderway()
        #expect(journal.underway() == nil)
        #expect(journal.route(of: underway.id).isEmpty)
    }

    @Test("The route is appended a write at a time and read back in order")
    func routeIsAppended() {
        let journal = journal()
        defer { forget(journal) }
        let outing = UUID()
        let fixes = (0..<4).map { LocationFix(Coordinate(latitude: 48.86 + Double($0) * 0.001, longitude: 2.33)) }
        journal.keepRoute(Array(fixes.prefix(3)), of: outing)
        journal.keepRoute(Array(fixes.suffix(1)), of: outing)
        journal.keepRoute([], of: outing)
        #expect(journal.route(of: outing) == fixes)
    }

    @Test("Pauses open and close as the outing changes sides, once each")
    func pauses() {
        var underway = OutingJournal.Underway(id: UUID(), session: session, writtenAt: referenceNoon)
        let pausedAt = referenceNoon.addingTimeInterval(60)
        let resumedAt = referenceNoon.addingTimeInterval(90)
        underway.note(session, isPaused: false, at: referenceNoon.addingTimeInterval(10))
        #expect(underway.pauses.isEmpty)
        underway.note(session, isPaused: true, at: pausedAt)
        underway.note(session, isPaused: true, at: referenceNoon.addingTimeInterval(70))
        #expect(underway.pauses == [OutingJournal.Pause(start: pausedAt, end: nil)])
        underway.note(session, isPaused: false, at: resumedAt)
        underway.note(session, isPaused: false, at: referenceNoon.addingTimeInterval(100))
        #expect(underway.pauses == [OutingJournal.Pause(start: pausedAt, end: resumedAt)])
        #expect(underway.writtenAt == referenceNoon.addingTimeInterval(100))
    }

    @Test("A journal is its outing's when the starts agree to the second")
    func continuesTheSameStart() {
        let underway = OutingJournal.Underway(id: UUID(), session: session, writtenAt: referenceNoon)
        #expect(underway.continues(startedAt: referenceNoon.addingTimeInterval(0.4)))
        #expect(!underway.continues(startedAt: referenceNoon.addingTimeInterval(2)))
    }

    @Test("An outing no session takes back ends where it was last written")
    func endedWhereLastWritten() throws {
        let writtenAt = referenceNoon.addingTimeInterval(900)
        let underway = OutingJournal.Underway(id: UUID(), session: session, writtenAt: writtenAt)
        let ended = try #require(underway.ended)
        #expect(ended.endedAt == writtenAt)
        #expect(ended.elapsed == 754.5)
        #expect(ended.distanceMeters == 1_212.25)

        // Left in a pause: the outing ended when the pause began.
        var paused = underway
        let pausedAt = referenceNoon.addingTimeInterval(700)
        paused.note(session, isPaused: true, at: pausedAt)
        paused.writtenAt = referenceNoon.addingTimeInterval(950)
        #expect(paused.ended?.endedAt == pausedAt)

        // Killed before anything was measured: nothing to save.
        let empty = OutingJournal.Underway(id: UUID(), session: SessionRecord(startedAt: referenceNoon), writtenAt: referenceNoon)
        #expect(empty.ended == nil)
    }

    @Test("Finished outings wait one file each, oldest first, until forgotten")
    func unsavedOutings() {
        let journal = journal()
        defer { forget(journal) }
        var first = session
        first.endedAt = referenceNoon.addingTimeInterval(900)
        first.stepsByActivity = [.walking: 900, .running: 580]
        var second = SessionRecord(startedAt: referenceNoon.addingTimeInterval(3_600), elapsed: 300, activity: .cycling)
        second.endedAt = referenceNoon.addingTimeInterval(3_900)

        journal.keepUnsaved(second)
        journal.keepUnsaved(first)
        // Kept again after a retry that failed: still one file.
        journal.keepUnsaved(first)
        #expect(journal.unsaved() == [first, second])

        journal.forgetUnsaved(startedAt: first.startedAt)
        #expect(journal.unsaved() == [second])
        journal.forgetUnsaved(startedAt: second.startedAt)
        #expect(journal.unsaved().isEmpty)
    }

    @Test("A finished outing keeps its route, whatever clears the outing under way (#1046)")
    func unsavedRoute() async {
        let journal = journal()
        defer { forget(journal) }
        let outing = UUID()
        let fixes = (0..<3).map { LocationFix(Coordinate(latitude: 48.86 + Double($0) * 0.001, longitude: 2.33)) }
        journal.keepRoute(fixes, of: outing)
        journal.keepUnsaved(session, routeOf: outing)
        // Kept again after a retry that failed, then the next outing starts.
        journal.keepUnsaved(session, routeOf: outing)
        journal.forgetUnderway()
        #expect(await journal.unsavedRoute(startedAt: session.startedAt) == fixes)

        journal.forgetUnsaved(startedAt: session.startedAt)
        #expect(await journal.unsavedRoute(startedAt: session.startedAt).isEmpty)
    }

    @Test("A damaged file is dropped")
    func damagedFilesAreDropped() throws {
        let journal = journal()
        defer { forget(journal) }
        let file = journal.directory.appending(path: "underway.json")
        journal.keep(OutingJournal.Underway(id: UUID(), session: session, writtenAt: referenceNoon))

        try Data(#"{"version":1,"content":{"id":"#.utf8).write(to: file)
        #expect(journal.underway() == nil)
        #expect(!FileManager.default.fileExists(atPath: file.path(percentEncoded: false)))

        let unsaved = journal.directory.appending(path: "Unsaved/1.json")
        try FileManager.default.createDirectory(at: unsaved.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("{}".utf8).write(to: unsaved)
        #expect(journal.unsaved().isEmpty)
        #expect(!FileManager.default.fileExists(atPath: unsaved.path(percentEncoded: false)))
    }

    @Test("Files written by another version are read, not dropped (#1721)")
    func otherVersionsAreRead() throws {
        let journal = journal()
        defer { forget(journal) }
        func rewrite(_ path: String) throws {
            let file = journal.directory.appending(path: path)
            let written = try String(contentsOf: file, encoding: .utf8)
            try #require(written.contains(#""version":1"#))
            try Data(written.replacingOccurrences(of: #""version":1"#, with: #""version":2"#).utf8).write(to: file)
        }
        let underway = OutingJournal.Underway(id: UUID(), session: session, writtenAt: referenceNoon)
        journal.keep(underway)
        try rewrite("underway.json")
        #expect(journal.underway() == underway)

        var ended = session
        ended.endedAt = referenceNoon.addingTimeInterval(900)
        journal.keepUnsaved(ended)
        let unsaved = journal.directory.appending(path: "Unsaved")
        let kept = try FileManager.default.contentsOfDirectory(atPath: unsaved.path(percentEncoded: false))
        let name = try #require(kept.first)
        try rewrite("Unsaved/\(name)")
        #expect(journal.unsaved() == [ended])
    }

    @Test("An outing kept before a field existed is read with that field's default (#1721)")
    func missingFieldsTakeTheirDefault() throws {
        let journal = journal()
        defer { forget(journal) }
        let unsaved = journal.directory.appending(path: "Unsaved", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: unsaved, withIntermediateDirectories: true)
        let json = #"{"version":0,"content":{"startedAt":100,"endedAt":800,"elapsed":640,"steps":900,"distanceMeters":812.5}}"#
        try Data(json.utf8).write(to: unsaved.appending(path: "1.json"))

        let read = try #require(journal.unsaved().first)
        #expect(read == SessionRecord(
            startedAt: Date(timeIntervalSinceReferenceDate: 100),
            endedAt: Date(timeIntervalSinceReferenceDate: 800),
            elapsed: 640,
            steps: 900,
            distanceMeters: 812.5
        ))
    }

    @Test("A file of another version that does not decode stays, for a version that can read it (#1721)")
    func unreadableOtherVersionIsKept() throws {
        let journal = journal()
        defer { forget(journal) }
        let file = journal.directory.appending(path: "Unsaved/1.json")
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(#"{"version":2,"content":{"began":100}}"#.utf8).write(to: file)

        #expect(journal.unsaved().isEmpty)
        #expect(FileManager.default.fileExists(atPath: file.path(percentEncoded: false)))
    }

    @Test("A file written by version 1 still reads")
    func versionOneFormat() throws {
        let journal = journal()
        defer { forget(journal) }
        let file = journal.directory.appending(path: "underway.json")
        try FileManager.default.createDirectory(at: journal.directory, withIntermediateDirectories: true)
        let json = """
        {"version":1,"content":{"id":"6F1B7C0E-3C0B-4E0B-9B43-0C6E3C0A1D11","writtenAt":1000,\
        "pauses":[{"start":400},{"start":600,"end":700}],\
        "session":{"startedAt":100,"elapsed":640,"steps":900,"distanceMeters":812.5,\
        "elevationGainMeters":12,"elevationLossMeters":4,"activity":"running"}}}
        """
        try Data(json.utf8).write(to: file)

        let underway = try #require(journal.underway())
        #expect(underway.session.startedAt == Date(timeIntervalSinceReferenceDate: 100))
        #expect(underway.session.activity == .running)
        #expect(underway.session.distanceMeters == 812.5)
        #expect(underway.session.elevationLossMeters == 4)
        #expect(underway.session.bodyMassKg == nil)
        #expect(underway.pauses.count == 2)
        #expect(underway.writtenAt == Date(timeIntervalSinceReferenceDate: 1_000))
    }

    @Test("Santé has an outing when a workout has its start and its end")
    func alreadySaved() {
        var record = session
        #expect(!OutingJournal.isSaved(record, among: []))
        let end = referenceNoon.addingTimeInterval(900)
        record.endedAt = end
        func workout(from start: Date, to end: Date) -> WorkoutSummary {
            WorkoutSummary(
                id: UUID(), startedAt: start, endedAt: end, durationSeconds: 754, distanceKm: 1.2, activeCalories: 60, sourceName: "Foulée"
            )
        }
        #expect(OutingJournal.isSaved(record, among: [workout(from: referenceNoon.addingTimeInterval(0.3), to: end)]))
        #expect(!OutingJournal.isSaved(record, among: [workout(from: referenceNoon, to: end.addingTimeInterval(60))]))
        #expect(!OutingJournal.isSaved(record, among: [workout(from: referenceNoon.addingTimeInterval(-3_600), to: end)]))
    }
}
