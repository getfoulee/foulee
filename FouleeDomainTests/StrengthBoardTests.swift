import FouleeDomain
import Foundation
import Testing

@Suite("Strength board")
struct StrengthBoardTests {
    private let french = Locale(identifier: "fr_FR")
    private let now = Date(timeIntervalSince1970: 1_754_000_000)

    private func status() -> StrengthStatus {
        var status = StrengthStatus(sets: 2, rest: RestDuration(seconds: 90))
        status.exerciseName = "Squat"
        status.reps = 10
        status.loadKilograms = 40
        status.lastTime = "La dernière fois : 10 × 37,5 kg"
        return status
    }

    @Test("Waiting: the exercise and the target, the last time under them")
    func waiting() {
        let board = status().board(locale: french)
        #expect(board.phase == .waiting)
        #expect(board.header == "Renfo · série 3")
        #expect(board.exercise == "Squat")
        #expect(board.target == "10\u{00A0}×\u{00A0}40")
        #expect(board.targetCaption == "kg visés")
        #expect(board.lastTime != nil)
    }

    @Test("A set: its number and exercise in the header, the target kept")
    func set() {
        var status = status()
        status.setStartedAt = now
        let board = status.board(locale: french)
        #expect(board.phase == .set(since: now))
        #expect(board.header == "Série 3 · Squat")
        #expect(board.leadingCaption == "série en cours")
    }

    @Test("A rest: the set done on the right, the next set's number under the countdown")
    func rest() {
        var status = status()
        status.restUntil = now.addingTimeInterval(72)
        status.doneReps = 10
        status.doneLoadKilograms = 40
        let board = status.board(locale: french)
        #expect(board.phase == .rest(until: now.addingTimeInterval(72)))
        #expect(board.leadingCaption == "avant la série 3")
        #expect(board.targetCaption == "fait")
    }

    @Test("During a rest, the heart rate's drop since the set ended")
    func recovery() {
        var metrics = WatchWorkoutMetrics(elapsed: 900, steps: 0, distanceMeters: 0, activeCalories: 120, heartRate: 104)
        var status = status()
        status.restUntil = now.addingTimeInterval(60)  // the set ended 30 s ago
        metrics.strength = status
        metrics.heartRateTrace = [
            HeartRateReading(date: now.addingTimeInterval(-36), bpm: 132),
            HeartRateReading(date: now.addingTimeInterval(-6), bpm: 118)
        ]
        #expect(metrics.restRecovery == 28)
        metrics.heartRate = 140
        #expect(metrics.restRecovery == nil)
    }
}
