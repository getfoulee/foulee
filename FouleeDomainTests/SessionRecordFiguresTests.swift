import Foundation
import Testing
@testable import FouleeDomain

/// The iPhone's end-of-session screen, told by the sport (#1018).
@Suite("Session record figures")
struct SessionRecordFiguresTests {
    private let start = Date(timeIntervalSinceReferenceDate: 800_000_000)
    private let french = Locale(identifier: "fr_FR")

    private func record(_ activity: SessionActivity, steps: Int = 0, meters: Double = 0, climb: Double = 0) -> SessionRecord {
        SessionRecord(
            startedAt: start,
            endedAt: start.addingTimeInterval(1_800),
            elapsed: 1_800,
            steps: steps,
            distanceMeters: meters,
            elevationGainMeters: climb,
            activity: activity
        )
    }

    @Test("A walk shows its distance, pace, climb and steps")
    func walk() {
        let figures = record(.walking, steps: 4_321, meters: 3_200, climb: 42).finishedFigures(locale: french)
        #expect(figures.map(\.kind) == [.distance, .pace, .climb, .steps])
    }

    @Test("A strength session shows no steps and no distance")
    func strength() {
        let figures = record(.strength).finishedFigures(locale: french)
        #expect(!figures.contains { $0.kind == .steps || $0.kind == .distance })
        #expect(figures.map(\.kind) == [.calories])
    }

    @Test("A ride is told by its speed, without steps")
    func ride() {
        let figures = record(.cycling, steps: 0, meters: 12_000).finishedFigures(locale: french)
        #expect(figures.first?.kind == .distance)
        #expect(figures.contains { $0.kind == .speed })
        #expect(!figures.contains { $0.kind == .steps })
    }

    @Test("The title names the sport")
    func title() {
        #expect(record(.walking).finishedTitle == "Marche terminée")
        #expect(record(.strength).finishedTitle == "Séance de renfo terminée")
    }
}
