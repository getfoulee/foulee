import Foundation
import Testing
@testable import FouleeDomain

/// A strength or interval session's notification, told by what the watch
/// counted (#906).
@Suite("Session highlight from the watch's detail")
struct SessionHighlightContentTests {
    private let start = Date(timeIntervalSinceReferenceDate: 800_000_000)
    private let press = StrengthExerciseID(rawValue: "custom-press")

    private func session(_ activity: RecordedActivity) -> WorkoutSummary {
        WorkoutSummary(
            id: UUID(),
            startedAt: start,
            endedAt: start.addingTimeInterval(50 * 60),
            durationSeconds: 50 * 60,
            distanceKm: 0,
            activeCalories: 200,
            sourceName: "Foulée",
            activity: activity
        )
    }

    private func strength(_ load: Double, sets: Int, at date: Date) -> SessionDetail {
        let done = (0..<sets).map { _ in StrengthSet(exercise: press, reps: 10, loadKilograms: load, start: date, end: date) }
        return SessionDetail(
            leg: OutingLeg(outingID: UUID(), index: 0),
            start: date,
            strength: StrengthSession(sets: done),
            exerciseNames: [press: "Presse"]
        )
    }

    @Test("A strength session says its sets and its volume")
    func sets() throws {
        let detail = strength(20, sets: 3, at: start)
        let highlight = try #require(SessionHighlight.content(of: session(.strength), details: [detail], among: [detail]))
        #expect(highlight.angle == .arrival)
        #expect(highlight.body == "3 séries, 600\u{00A0}kg en 50 min. Le détail t'attend.")
    }

    @Test("A load record is told first")
    func record() throws {
        let before = strength(40, sets: 2, at: start.addingTimeInterval(-86_400 * 7))
        let detail = strength(45, sets: 2, at: start)
        let highlight = try #require(SessionHighlight.content(of: session(.strength), details: [detail], among: [before, detail]))
        #expect(highlight.angle == .record)
        #expect(highlight.title == "Nouveau record : Presse")
        #expect(highlight.body == "45\u{00A0}kg, ta charge la plus lourde. 2 séries, 900\u{00A0}kg.")
    }

    @Test("An interval session says its repetitions")
    func intervals() throws {
        let efforts = (1...8).map { repetition in
            let begin = start.addingTimeInterval(Double(repetition) * 60)
            let end = begin.addingTimeInterval(30)
            return IntervalStepRecord(kind: .work, repetition: repetition, start: begin, end: end, distanceMeters: nil)
        }
        let detail = SessionDetail(leg: OutingLeg(outingID: UUID(), index: 0), start: start, intervals: efforts)
        let highlight = try #require(SessionHighlight.content(of: session(.hiit), details: [detail], among: [detail]))
        #expect(highlight.body == "8\u{00A0}×\u{00A0}30\u{00A0}s en 50 min. Le détail t'attend.")
    }

    @Test("Without a detail, the usual highlight speaks")
    func none() {
        #expect(SessionHighlight.content(of: session(.strength), details: [], among: []) == nil)
    }
}
