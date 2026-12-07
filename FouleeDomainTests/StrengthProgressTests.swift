import FouleeDomain
import Foundation
import Testing

/// Progress from the sets kept on the iPhone (#885).
@Suite("Strength progress")
struct StrengthProgressTests {
    private let day: TimeInterval = 86_400
    private let start = Date(timeIntervalSinceReferenceDate: 800_000_000)
    private let bench = StrengthExerciseID(rawValue: "bench-press")
    private let squat = StrengthExerciseID(rawValue: "squat")

    private struct Lift {
        var exercise: StrengthExerciseID
        var reps: Int?
        var load: Double?
        init(_ exercise: StrengthExerciseID, _ reps: Int?, _ load: Double?) {
            self.exercise = exercise
            self.reps = reps
            self.load = load
        }
    }

    private func session(_ dayIndex: Int, _ lifts: [Lift]) -> SessionDetail {
        let date = start.addingTimeInterval(Double(dayIndex) * day)
        let sets = lifts.map { StrengthSet(exercise: $0.exercise, reps: $0.reps, loadKilograms: $0.load, start: date, end: date) }
        return SessionDetail(leg: OutingLeg(outingID: UUID(), index: 0), start: date, strength: StrengthSession(sets: sets))
    }

    @Test("Epley: 10 reps at 40 kg estimate 53 kg, one rep is the load itself")
    func epley() throws {
        let estimate = try #require(StrengthProgress.estimatedOneRepMax(reps: 10, loadKilograms: 40))
        #expect(abs(estimate - 53.33) < 0.01)
        #expect(StrengthProgress.estimatedOneRepMax(reps: 1, loadKilograms: 100) == 100)
        #expect(StrengthProgress.estimatedOneRepMax(reps: 20, loadKilograms: 40) == nil)
        #expect(StrengthProgress.estimatedOneRepMax(reps: 10, loadKilograms: nil) == nil)
    }

    @Test("An exercise's history: its heaviest load and its volume, session by session")
    func history() {
        let details = [
            session(1, [Lift(bench, 10, 40), Lift(bench, 8, 45), Lift(squat, 5, 80)]),
            session(0, [Lift(bench, 10, 35)])
        ]
        let history = StrengthProgress.history(of: bench, in: details)
        #expect(history.map(\.maxLoadKilograms) == [35, 45])
        #expect(history.last?.volumeKilograms == 760)
        #expect(history.last?.sets == 2)
    }

    @Test("A heavier load than ever is a record, a first session is not")
    func records() {
        let first = session(0, [Lift(bench, 10, 40)])
        let second = session(1, [Lift(bench, 8, 45), Lift(squat, 5, 80)])
        let third = session(2, [Lift(bench, 8, 45)])
        let all = [first, second, third]
        #expect(StrengthProgress.records(in: first, among: all).isEmpty)
        let records = StrengthProgress.records(in: second, among: all)
        #expect(records.map(\.exercise) == [bench])
        #expect(records.first?.loadKilograms == 45)
        #expect(StrengthProgress.records(in: third, among: all).isEmpty)
    }

    @Test("The week's sets add up by main muscle")
    func muscles() {
        let details = [session(0, [Lift(bench, 10, 40), Lift(bench, 10, 40), Lift(squat, 5, 80)]), session(9, [Lift(squat, 5, 80)])]
        let week = DateInterval(start: start, duration: 7 * day)
        let groups = StrengthProgress.setsByMuscle(in: details, during: week)
        #expect(groups.map(\.group) == [.chest, .legs])
        #expect(groups.map(\.sets) == [2, 1])
    }
}
