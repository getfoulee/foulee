import FouleeDomain
import Foundation
import Testing

/// What Santé cannot keep of a session, sent to the iPhone (#881).
@Suite("Session details")
struct SessionDetailTests {
    private let start = Date(timeIntervalSinceReferenceDate: 800_000_000)
    private let french = Locale(identifier: "fr_FR")
    private let bench = StrengthExerciseID(rawValue: "bench-press")

    private func set(_ reps: Int?, _ load: Double?, _ exercise: StrengthExerciseID? = nil) -> StrengthSet {
        StrengthSet(exercise: exercise ?? bench, reps: reps, loadKilograms: load, start: start, end: start.addingTimeInterval(30))
    }

    private func detail(_ leg: OutingLeg, at offset: TimeInterval = 0) -> SessionDetail {
        SessionDetail(leg: leg, start: start.addingTimeInterval(offset), strength: StrengthSession(sets: [set(10, 40)]))
    }

    @Test("A detail crosses WatchConnectivity and back")
    func transfer() throws {
        let custom = StrengthExerciseID(rawValue: "custom-1")
        let sent = SessionDetail(
            leg: OutingLeg(outingID: UUID(), index: 0),
            start: start,
            strength: StrengthSession(sets: [set(10, 40), set(12, nil, custom)]),
            intervals: [
                IntervalStepRecord(kind: .work, repetition: 1, start: start, end: start.addingTimeInterval(90), distanceMeters: 400)
            ],
            exerciseNames: [custom: "Presse à mollets"]
        )
        let received = try #require(SessionDetail(transferUserInfo: sent.transferUserInfo))
        #expect(received == sent)
        #expect(received.exerciseName(custom) == "Presse à mollets")
        #expect(SessionDetail(transferUserInfo: ["lastSport": Data()]) == nil)

        var newer = sent
        newer.version = SessionDetail.currentVersion + 1
        #expect(SessionDetail(transferUserInfo: newer.transferUserInfo) == nil)
    }

    @Test("One detail per leg, the newest first, empty ones dropped")
    func adding() {
        let leg = OutingLeg(outingID: UUID(), index: 0)
        let other = OutingLeg(outingID: UUID(), index: 0)
        var list = SessionDetails.adding(detail(leg), to: [])
        list = SessionDetails.adding(detail(other, at: 3_600), to: list)
        list = SessionDetails.adding(detail(leg, at: 10), to: list)
        #expect(list.map(\.leg) == [other, leg])
        #expect(list.last?.start == start.addingTimeInterval(10))
        #expect(SessionDetails.adding(SessionDetail(leg: leg, start: start), to: []).isEmpty)
        #expect(SessionDetails.details(of: [leg], in: list).count == 1)
    }

    @Test("A detail stamped on the workout reads back from Santé")
    func workoutMetadata() throws {
        let sent = detail(OutingLeg(outingID: UUID(), index: 1))
        let metadata = sent.workoutMetadata
        #expect(metadata[FouleeWorkoutMetadata.sessionDetail] is String, "HealthKit metadata keeps text")
        #expect(try #require(SessionDetail(workoutMetadata: metadata)) == sent)
        #expect(SessionDetail(workoutMetadata: nil) == nil)
        #expect(SessionDetail(workoutMetadata: [FouleeWorkoutMetadata.sessionDetail: "{"]) == nil)

        var newer = sent
        newer.version = SessionDetail.currentVersion + 1
        #expect(SessionDetail(workoutMetadata: newer.workoutMetadata) == nil)

        // Sets of a newer format under a detail of this one: not read either.
        var newerSets = sent
        newerSets.strength?.version = StrengthSession.currentVersion + 1
        #expect(SessionDetail(workoutMetadata: newerSets.workoutMetadata) == nil)
        #expect(SessionDetail(transferUserInfo: newerSets.transferUserInfo) == nil)
    }

    @Test("A detail found in Santé never replaces the one kept")
    func addingMissing() {
        let leg = OutingLeg(outingID: UUID(), index: 0)
        let other = OutingLeg(outingID: UUID(), index: 0)
        var corrected = detail(leg)
        corrected.strength = StrengthSession(sets: [set(8, 45)])
        let kept = SessionDetails.adding(corrected, to: [])

        let list = SessionDetails.addingMissing([detail(leg), detail(other, at: 60)], to: kept)
        #expect(list.count == 2)
        #expect(SessionDetails.details(of: [leg], in: list) == [corrected])
        #expect(SessionDetails.details(of: [other], in: list).count == 1)
    }

    @Test("Sets group by exercise in the order done")
    func blocks() {
        let squat = StrengthExerciseID(rawValue: "squat")
        let session = StrengthSession(sets: [set(10, 40), set(10, 40), set(8, 60, squat), set(9, 40)])
        #expect(session.blocks.map(\.exercise) == [bench, squat, bench])
        #expect(session.blocks.map(\.sets.count) == [2, 1, 1])
    }

    @Test("A block reads « 10·10·9 × 40 kg », or set by set when the load moved")
    func blockText() {
        let same = StrengthExerciseBlock(exercise: bench, sets: [set(10, 40), set(10, 40), set(9, 40)])
        #expect(same.text(locale: french) == "10·10·9\u{00A0}×\u{00A0}40\u{00A0}kg")
        let moved = StrengthExerciseBlock(exercise: bench, sets: [set(10, 40), set(8, 45)])
        #expect(moved.text(locale: french) == "10\u{00A0}×\u{00A0}40\u{00A0}kg, 8\u{00A0}×\u{00A0}45\u{00A0}kg")
        let bodyWeight = StrengthExerciseBlock(exercise: bench, sets: [set(15, nil), set(12, nil)])
        #expect(bodyWeight.text(locale: french).hasPrefix("15·12"))
        let blank = StrengthExerciseBlock(exercise: nil, sets: [set(nil, nil), set(nil, nil)])
        #expect(blank.text(locale: french).hasPrefix("2"))
    }

    @Test("VoiceOver hears each set in words")
    func spoken() {
        let block = StrengthExerciseBlock(exercise: bench, sets: [set(10, 40), set(nil, nil)])
        let text = block.spokenText(locale: french)
        #expect(text.contains("10"))
        #expect(text.contains("40"))
        #expect(!text.contains("×"))
    }
}
