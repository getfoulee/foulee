import Foundation
import Testing
@testable import FouleeDomain

/// The session data leaves `UserDefaults` for files (#1600) without losing
/// what v1.74.1 stored.
@Suite("Session data file")
struct SessionDataFileTests {
    private final class Store: SettingsKeyValueStore {
        var values: [String: Any] = [:]
        func object(forKey key: String) -> Any? { values[key] }
        func set(_ value: Any?, forKey key: String) { values[key] = value }
        func removeObject(forKey key: String) { values[key] = nil }
    }

    private struct Full: Error {}
    private struct Locked: Error {}

    /// Counts the files written, and fails when told to.
    private final class Disk: @unchecked Sendable {
        var writes = 0
        var failsWrites = false
        /// A file that is there and cannot be read, as before the first
        /// unlock.
        var failsReads = false
        /// What a file that exists reads as, in place of its content.
        var readsBack: Data?

        var access: FileAccess {
            FileAccess(
                read: { [self] in
                    if failsReads { throw Locked() }
                    return try FileAccess.protected.read($0).map { readsBack ?? $0 }
                },
                write: { [self] data, url in
                    if failsWrites { throw Full() }
                    writes += 1
                    try FileAccess.protected.write(data, url)
                },
                remove: FileAccess.protected.remove
            )
        }
    }

    private static let key = "watch.sessionDetails"

    private let store = Store()
    private let disk = Disk()
    private let directory = FileManager.default.temporaryDirectory.appending(path: "SessionData-\(UUID().uuidString)")

    private var file: SessionDataFile<[SessionDetail]> {
        var storage = SessionDataStorage(legacy: store, directory: directory)
        storage.access = disk.access
        return storage.file("session-details.json", legacyKey: Self.key) { newer, file in
            SessionDetails.addingMissing(file, to: newer)
        }
    }

    private var written: Data? {
        try? Data(contentsOf: directory.appending(path: "session-details.json"))
    }

    private func forget() {
        try? FileManager.default.removeItem(at: directory)
    }

    private func detail(reps: Int, outing: UUID = UUID()) -> SessionDetail {
        let set = StrengthSet(reps: reps, start: referenceNoon, end: referenceNoon.addingTimeInterval(30))
        return SessionDetail(leg: OutingLeg(outingID: outing, index: 0), start: referenceNoon, strength: StrengthSession(sets: [set]))
    }

    // MARK: - What v1.74.1 stored

    static let sessionDetails = Data(
        #"""
        [{"version":1,"outingID":"6F1B7C0E-3C0B-4E0B-9B43-0C6E3C0A1D11","legIndex":0,"start":788270400,\#
        "strength":{"version":1,"sets":[\#
        {"exercise":"bench-press","reps":10,"loadKilograms":40,"start":788270460,"end":788270495.5},\#
        {"exercise":"custom-3F2A","reps":12,"loadKilograms":27.5,"start":788270600,"end":788270641},\#
        {"start":788270760,"end":788270790}]},\#
        "exerciseNames":["custom-3F2A","Tirage poulie"]},\#
        {"version":1,"outingID":"0B9C2D6A-51C4-4E57-8F0A-9D1E6A7B2C33","legIndex":1,"start":788184000,\#
        "intervals":[{"kind":"warmUp","start":788184000,"end":788184600},\#
        {"kind":"work","repetition":1,"start":788184600,"end":788184690,"distanceMeters":400},\#
        {"kind":"recovery","repetition":1,"start":788184690,"end":788184780}],\#
        "exerciseNames":[]}]
        """#.utf8
    )

    static let workoutLegLedger = Data(
        #"""
        {"links":[\#
        {"workoutID":"A3D1E0B2-7C4F-4D0A-8E55-1F2B3C4D5E6F","outingID":"6F1B7C0E-3C0B-4E0B-9B43-0C6E3C0A1D11","legIndex":0},\#
        {"workoutID":"C7E9F1A4-2B3D-4C5E-9F60-7A8B9C0D1E2F","outingID":"0B9C2D6A-51C4-4E57-8F0A-9D1E6A7B2C33","legIndex":1}],\#
        "anchor":"YnBsaXN0MDA="}
        """#.utf8
    )

    static let garminPendingOutings = Data(
        #"""
        [{"activity":"running","startedAt":788270400,"endedAt":788272215,"durationSeconds":1800,\#
        "distanceMeters":5120,"ascentMeters":42,"descentMeters":38,"steps":5310,\#
        "route":[{"latitude":48.83512,"longitude":2.43876},{"latitude":48.83601,"longitude":2.44102}]},\#
        {"activity":"walking","startedAt":788184000,"endedAt":788186400,"durationSeconds":2400,\#
        "distanceMeters":2900,"steps":3800}]
        """#.utf8
    )

    @Test("The session details of v1.74.1 are read")
    func readsSessionDetails() throws {
        let details = try JSONStorage.decode([SessionDetail].self, from: Self.sessionDetails)
        let strength = try #require(details.first)
        #expect(strength.leg == OutingLeg(outingID: try #require(UUID(uuidString: "6F1B7C0E-3C0B-4E0B-9B43-0C6E3C0A1D11")), index: 0))
        #expect(strength.start == Date(timeIntervalSinceReferenceDate: 788_270_400))
        #expect(strength.strength?.sets.map(\.reps) == [10, 12, nil])
        #expect(strength.strength?.sets.map(\.loadKilograms) == [40, 27.5, nil])
        #expect(strength.strength?.sets.first?.exercise == StrengthExerciseID(rawValue: "bench-press"))
        #expect(strength.strength?.sets.first?.end == Date(timeIntervalSinceReferenceDate: 788_270_495.5))
        #expect(strength.exerciseNames == [StrengthExerciseID(rawValue: "custom-3F2A"): "Tirage poulie"])
        let intervals = try #require(details.last)
        #expect(intervals.legIndex == 1)
        #expect(intervals.strength == nil)
        #expect(intervals.intervals?.map(\.kind) == [.warmUp, .work, .recovery])
        #expect(intervals.intervals?.map(\.repetition) == [nil, 1, 1])
        #expect(intervals.intervals?.map(\.distanceMeters) == [nil, 400, nil])
    }

    @Test("The deletion ledger of v1.74.1 is read")
    func readsLedger() throws {
        let ledger = try JSONStorage.decode(WorkoutLegLedger.self, from: Self.workoutLegLedger)
        #expect(ledger.anchor == Data("bplist00".utf8))
        #expect(ledger.links.map(\.legIndex) == [0, 1])
        #expect(ledger.links.first?.workoutID == UUID(uuidString: "A3D1E0B2-7C4F-4D0A-8E55-1F2B3C4D5E6F"))
        #expect(ledger.links.first?.leg.outingID == UUID(uuidString: "6F1B7C0E-3C0B-4E0B-9B43-0C6E3C0A1D11"))
    }

    @Test("The pending Garmin outings of v1.74.1 are read, with and without a route")
    func readsPendingOutings() throws {
        let outings = try JSONStorage.decode([GarminSessionSummary].self, from: Self.garminPendingOutings)
        let run = GarminSessionSummary(
            activity: .running,
            startedAt: Date(timeIntervalSinceReferenceDate: 788_270_400),
            endedAt: Date(timeIntervalSinceReferenceDate: 788_272_215),
            durationSeconds: 1_800,
            distanceMeters: 5_120,
            ascentMeters: 42,
            descentMeters: 38,
            steps: 5_310,
            route: [Coordinate(latitude: 48.83512, longitude: 2.43876), Coordinate(latitude: 48.83601, longitude: 2.44102)]
        )
        let walk = GarminSessionSummary(
            activity: .walking,
            startedAt: Date(timeIntervalSinceReferenceDate: 788_184_000),
            endedAt: Date(timeIntervalSinceReferenceDate: 788_186_400),
            durationSeconds: 2_400,
            distanceMeters: 2_900,
            steps: 3_800
        )
        #expect(outings == [run, walk])
    }

    // MARK: - The move

    @Test("With nothing stored, nothing is moved and the first write makes the file")
    func nothingToMove() throws {
        defer { forget() }
        #expect(try file.value() == nil)
        #expect(disk.writes == 0)

        let kept = [detail(reps: 8)]
        file.write(kept)
        #expect(try file.value() == kept)
        #expect(written != nil)
        #expect(store.values.isEmpty)
    }

    @Test("The old value becomes the file, byte for byte, and its key goes")
    func moves() throws {
        defer { forget() }
        store.values[Self.key] = Self.sessionDetails

        let stored = try JSONStorage.decode([SessionDetail].self, from: Self.sessionDetails)
        #expect(try file.value() == stored)
        #expect(written == Self.sessionDetails)
        #expect(store.values[Self.key] == nil)
        #expect(file.isSettled)
    }

    @Test("A second launch moves nothing again")
    func movesOnce() throws {
        defer { forget() }
        store.values[Self.key] = Self.sessionDetails
        _ = try file.value()
        let writes = disk.writes

        #expect(try file.data() == Self.sessionDetails)
        #expect(try file.data() == Self.sessionDetails)
        #expect(disk.writes == writes)
    }

    @Test("A move cut between the file and the key's removal is finished, the data read all along")
    func interrupted() throws {
        defer { forget() }
        store.values[Self.key] = Self.sessionDetails
        try FileProtection.write(Self.sessionDetails, to: directory.appending(path: "session-details.json"))

        #expect(try file.data() == Self.sessionDetails)
        #expect(store.values[Self.key] == nil)
        #expect(written == Self.sessionDetails)
    }

    @Test("A file that cannot be written leaves the old value in place, read and written there, until a later launch")
    func writeFails() throws {
        defer { forget() }
        store.values[Self.key] = Self.sessionDetails
        disk.failsWrites = true

        #expect(try file.data() == Self.sessionDetails)
        #expect(store.values[Self.key] as? Data == Self.sessionDetails)
        #expect(written == nil)
        #expect(!file.isSettled)

        let kept = [detail(reps: 8)]
        file.write(kept)
        #expect(try file.value() == kept)
        #expect(written == nil)

        disk.failsWrites = false
        #expect(try file.value() == kept)
        #expect(store.values[Self.key] == nil)
        #expect(written != nil)
    }

    @Test("A file that does not read back as written is removed, and the old value stays")
    func readBackDiffers() throws {
        defer { forget() }
        store.values[Self.key] = Self.sessionDetails
        disk.readsBack = Data("[]".utf8)

        _ = try file.data()
        #expect(store.values[Self.key] as? Data == Self.sessionDetails)
        disk.readsBack = nil
        #expect(written == nil)

        #expect(try file.data() == Self.sessionDetails)
        #expect(store.values[Self.key] == nil)
    }

    @Test("An old value that does not decode stays under its key, untouched")
    func unreadableStays() throws {
        defer { forget() }
        let unreadable = Data(#"[{"from":"a later version"}]"#.utf8)
        store.values[Self.key] = unreadable

        #expect(try file.value() == nil)
        #expect(try file.data() == unreadable)
        #expect(store.values[Self.key] as? Data == unreadable)
        #expect(written == nil)
        #expect(disk.writes == 0)
    }

    @Test("A key whose removal was not saved comes back older than the file: the file wins")
    func staleKeyLoses() throws {
        defer { forget() }
        store.values[Self.key] = Self.sessionDetails
        _ = try file.value()
        let newer = [detail(reps: 12)]
        file.write(newer)

        store.values[Self.key] = Self.sessionDetails
        #expect(try file.value() == newer)
        #expect(store.values[Self.key] == nil)
    }

    @Test("A key an older version wrote after the file is newer: it is moved in turn, the file's other details kept")
    func olderVersionWroteTheKey() throws {
        defer { forget() }
        store.values[Self.key] = Self.sessionDetails
        _ = try file.value()
        let outing = UUID()
        let onlyInFile = detail(reps: 6)
        file.write([detail(reps: 8, outing: outing), onlyInFile])

        let fromOlderVersion = detail(reps: 10, outing: outing)
        let olderKey = try JSONEncoder().encode([fromOlderVersion])
        store.values[Self.key] = olderKey

        let details = try #require(try file.value())
        #expect(details.count == 2)
        #expect(details.contains(fromOlderVersion))
        #expect(details.contains(onlyInFile))
        #expect(store.values[Self.key] == nil)

        // And that key, once moved, is not taken for a newer one again.
        store.values[Self.key] = olderKey
        file.write([onlyInFile])
        #expect(try file.value() == [onlyInFile])
    }
}

// MARK: - A file that cannot be read (#1705)

extension SessionDataFileTests {
    @Test("A file that cannot be read is not an absent one: the read throws rather than answer nothing")
    func unreadableFileThrows() throws {
        defer { forget() }
        let kept = [detail(reps: 8)]
        file.write(kept)

        disk.failsReads = true
        #expect(throws: Locked.self) { try file.data() }
        #expect(throws: Locked.self) { try file.value() }

        disk.failsReads = false
        #expect(try file.value() == kept)
    }

    @Test("While the file cannot be read, an old key is neither moved nor written, and the file keeps its details")
    func unreadableFileStopsTheMove() throws {
        defer { forget() }
        let onlyInFile = detail(reps: 6)
        file.write([onlyInFile])
        let fromOlderVersion = detail(reps: 10)
        let olderKey = try JSONEncoder().encode([fromOlderVersion])
        store.values[Self.key] = olderKey
        let before = try #require(written)
        let writes = disk.writes

        disk.failsReads = true
        #expect(throws: Locked.self) { try file.data() }
        file.write([detail(reps: 1)])
        #expect(store.values[Self.key] as? Data == olderKey)
        #expect(written == before)
        #expect(disk.writes == writes)

        disk.failsReads = false
        let details = try #require(try file.value())
        #expect(details.count == 2)
        #expect(details.contains(fromOlderVersion))
        #expect(details.contains(onlyInFile))
    }
}
