import Foundation
import Testing
@testable import FouleeDomain

/// The formats two builds exchange or one build keeps for good, against a
/// document checked in under `FouleeDomainTests/References/`.
///
/// A round trip proves that a build reads what it wrote itself. These prove
/// the two things a round trip cannot: that this build still reads a document
/// in the shape already written (the watch and the iPhone update separately,
/// and a session's detail stays in Santé's metadata for ever), and that what
/// it writes still holds every key and value a reader of that shape expects.
///
/// A format that changes on purpose gets a new reference beside the old one:
/// the old one must keep decoding.
@Suite("Reference formats")
struct ReferenceFormatTests {
    private final class BundleToken {}

    private final class Store: SettingsKeyValueStore {
        var values: [String: Any] = [:]
        func object(forKey key: String) -> Any? { values[key] }
        func set(_ value: Any?, forKey key: String) { values[key] = value }
        func removeObject(forKey key: String) { values[key] = nil }
    }

    private func reference(_ name: String) throws -> Data {
        let url = try #require(
            Bundle(for: BundleToken.self).url(forResource: name, withExtension: "json", subdirectory: "References"),
            "no FouleeDomainTests/References/\(name).json"
        )
        return try Data(contentsOf: url)
    }

    /// Whether `written` holds everything `reference` does: every key of an
    /// object with the same value, every element of an array in its place. A
    /// key `written` adds is what an older reader ignores.
    private func holds(_ written: Any, everythingIn reference: Any) -> Bool {
        switch (reference, written) {
        case (let reference as [String: Any], let written as [String: Any]):
            reference.allSatisfy { key, value in written[key].map { holds($0, everythingIn: value) } ?? false }
        case (let reference as [Any], let written as [Any]):
            reference.count == written.count && zip(written, reference).allSatisfy { holds($0, everythingIn: $1) }
        case (let reference as NSObject, let written as NSObject):
            reference == written
        default:
            false
        }
    }

    /// Today's encoding of `value` against the reference `name`.
    private func expectWritten(_ value: some Encodable, holdsReference name: String) throws {
        let written = try JSONEncoder().encode(value)
        let text = String(bytes: written, encoding: .utf8) ?? ""
        #expect(
            try holds(JSONSerialization.jsonObject(with: written), everythingIn: JSONSerialization.jsonObject(with: reference(name))),
            "\(name): written \(text)"
        )
    }

    private func date(_ seconds: TimeInterval) -> Date {
        Date(timeIntervalSinceReferenceDate: seconds)
    }

    private func uuid(_ suffix: String) throws -> UUID {
        try #require(UUID(uuidString: "6F1B7C0E-3C0B-4E0B-9B43-0C6E3C0A1D\(suffix)"))
    }

    // MARK: - Routines (#883)

    private func routines() throws -> RoutineBook {
        try RoutineBook(updatedAt: date(788_918_400), routines: [
            Routine(id: uuid("11"), name: "Haut du corps", content: .strength([
                RoutineExercise(
                    id: #require(UUID(uuidString: "0A6C1D7E-52A4-4B7B-8E55-2D1F3A4B5C61")),
                    exercise: StrengthExerciseID(rawValue: "bench-press"), sets: 4, reps: 10, loadKilograms: 42.5, restSeconds: 90
                ),
                RoutineExercise(
                    id: #require(UUID(uuidString: "0A6C1D7E-52A4-4B7B-8E55-2D1F3A4B5C62")),
                    exercise: StrengthExerciseID(rawValue: "push-up"), sets: 3, reps: 12, loadKilograms: nil, restSeconds: 60
                )
            ])),
            Routine(id: uuid("12"), name: "Fractionné 400 m", content: .intervals(
                sport: .running,
                plan: IntervalPlan(warmUp: .time(600), work: .distance(meters: 400), recovery: .open, repeats: 8, coolDown: .time(300))
            ))
        ])
    }

    @Test("The routines' reference reads from the application context and from the store")
    func routinesRead() throws {
        let data = try reference("routine-book")
        #expect(try RoutineBook(transferUserInfo: [RoutineBook.transferKey: data]) == routines())

        let store = Store()
        store.set(data, forKey: RoutineBook.storageKey)
        #expect(try RoutineBookPreference.read(from: store) == routines())
    }

    @Test("Today's routines hold everything the reference does")
    func routinesWritten() throws {
        try expectWritten(routines(), holdsReference: "routine-book")
    }

    // MARK: - Gyms (#982)

    private func gyms() throws -> GymBook {
        try GymBook(updatedAt: date(788_918_400), gyms: [
            Gym(id: uuid("21"), name: "Salle du quartier", emptyWeights: [
                StrengthExerciseID(rawValue: "leg-press"): 50,
                StrengthExerciseID(rawValue: "squat"): 15
            ]),
            Gym(id: uuid("22"), name: "Maison")
        ])
    }

    @Test("The gyms' reference reads from the application context and from the store")
    func gymsRead() throws {
        let data = try reference("gym-book")
        #expect(try GymBook(transferUserInfo: [GymBook.transferKey: data]) == gyms())

        let store = Store()
        store.set(data, forKey: GymBook.storageKey)
        #expect(try GymBookPreference.read(from: store) == gyms())
    }

    @Test("Today's gyms hold everything the reference does")
    func gymsWritten() throws {
        try expectWritten(gyms(), holdsReference: "gym-book")
    }

    // MARK: - A session's detail (#881, #995)

    private func detail() throws -> SessionDetail {
        try SessionDetail(
            leg: OutingLeg(outingID: uuid("31"), index: 1),
            start: date(788_918_400),
            strength: StrengthSession(sets: [
                StrengthSet(
                    exercise: StrengthExerciseID(rawValue: "bench-press"), reps: 10, loadKilograms: 42.5,
                    start: date(788_918_460), end: date(788_918_500)
                ),
                StrengthSet(start: date(788_918_590), end: date(788_918_630))
            ]),
            intervals: [
                IntervalStepRecord(kind: .work, repetition: 1, start: date(788_918_700), end: date(788_918_790), distanceMeters: 400),
                IntervalStepRecord(kind: .recovery, repetition: 1, start: date(788_918_790), end: date(788_918_850), distanceMeters: nil),
                IntervalStepRecord(kind: .coolDown, repetition: nil, start: date(788_918_850), end: date(788_919_150), distanceMeters: nil)
            ],
            exerciseNames: [StrengthExerciseID(rawValue: "custom-1"): "Tirage corde"]
        )
    }

    @Test("A detail's reference reads from Santé's metadata and from the watch's transfer")
    func detailRead() throws {
        let data = try reference("session-detail")
        let text = try #require(String(bytes: data, encoding: .utf8))
        #expect(try SessionDetail(workoutMetadata: [FouleeWorkoutMetadata.sessionDetail: text]) == detail())
        #expect(try SessionDetail(transferUserInfo: [SessionDetail.transferKey: data]) == detail())
    }

    @Test("Today's detail holds everything the reference does")
    func detailWritten() throws {
        try expectWritten(detail(), holdsReference: "session-detail")
    }

    // MARK: - The mirror (#278)

    private var snapshot: SessionSnapshot {
        SessionSnapshot(
            sentAt: date(788_918_400),
            outingStartedAt: date(788_917_800),
            activity: .running,
            phase: .active,
            steps: 2_480,
            distanceMeters: 1_830,
            activeCalories: 108,
            heartRate: 118,
            heartRateZone: 3,
            climbMeters: 12,
            descentMeters: 4,
            route: [MirroredRoutePortion(activity: .running, coordinates: [
                Coordinate(latitude: 48.85, longitude: 2.35), Coordinate(latitude: 48.86, longitude: 2.35)
            ])]
        )
    }

    @Test("The mirror's reference snapshot reads whole")
    func snapshotRead() throws {
        #expect(try JSONDecoder().decode(SessionSnapshot.self, from: reference("session-snapshot")) == snapshot)
    }

    @Test("Today's snapshot holds everything the reference does")
    func snapshotWritten() throws {
        try expectWritten(snapshot, holdsReference: "session-snapshot")
    }

    @Test("The mirror's commands keep their words", arguments: [
        (MirrorCommand.stop, "\"stop\""), (.pause, "\"pause\""), (.resume, "\"resume\"")
    ])
    func mirrorCommands(command: MirrorCommand, word: String) throws {
        #expect(try JSONDecoder().decode(MirrorCommand.self, from: Data(word.utf8)) == command)
        #expect(try String(bytes: JSONEncoder().encode(command), encoding: .utf8) == word)
    }
}
