import FouleeDomain
import Foundation
import Testing
@testable import Foulee

/// The live screen's two figures under the duration (#1418): the ones the
/// sport puts first, never a figure it does not have.
@Suite("Live figures")
struct LiveFiguresTests {
    private static let start = Date(timeIntervalSinceReferenceDate: 0)

    private func figures(
        _ activity: SessionActivity,
        elapsed: TimeInterval = 600,
        recentPace: TimeInterval? = 300,
        lastFixElapsed: TimeInterval? = 595
    ) -> LiveFigures {
        let session = SessionRecord(
            startedAt: Self.start,
            elapsed: elapsed,
            steps: 1_500,
            distanceMeters: 2_000,
            elevationGainMeters: 40,
            activity: activity
        )
        return LiveFigures(session: session, recentPace: recentPace, lastFixElapsed: lastFixElapsed)
    }

    @Test("Each sport puts its own two figures first", arguments: [
        (SessionActivity.running, [LiveFigure.Kind.pace, .distance]),
        (.walking, [.pace, .distance]),
        (.indoorRunning, [.pace, .distance]),
        (.cycling, [.speed, .distance]),
        (.hiking, [.climb, .distance]),
        (.strength, [.calories])
    ])
    func mainFiguresFollowTheSport(activity: SessionActivity, kinds: [LiveFigure.Kind]) {
        #expect(figures(activity).main.map(\.kind) == kinds)
    }

    @Test("A run reads its pace without the unit, which the caption says")
    func paceDropsTheUnit() throws {
        let pace = try #require(figures(.running).main.first)
        #expect(pace.value == "5'00\"")
        #expect(!pace.isPlaceholder)
    }

    @Test("A ride reads its speed to the kilometre per hour")
    func rideReadsItsSpeed() throws {
        let speed = try #require(figures(.cycling).main.first)
        #expect(speed.value == "12")
    }

    @Test("Before the first pace, the first minute says it is working it out")
    func firstMinuteSaysComputing() throws {
        let pace = try #require(figures(.running, elapsed: 30, recentPace: nil).main.first)
        #expect(pace.isPlaceholder)
        #expect(pace.value == String(localized: "Calcul…"))
    }

    @Test("A ride whose fixes stopped says the GPS is weak, not a speed")
    func silentGPSSaysWeak() throws {
        let speed = try #require(figures(.cycling, elapsed: 600, recentPace: nil, lastFixElapsed: 500).main.first)
        #expect(speed.isPlaceholder)
        #expect(speed.value == String(localized: "GPS faible"))
    }

    @Test("The quieter figures never repeat a main one")
    func secondaryNeverRepeats() {
        for activity in SessionActivity.allCases {
            let live = figures(activity)
            let main = Set(live.main.map(\.kind))
            #expect(live.secondary.allSatisfy { !main.contains($0.kind) }, "\(activity)")
        }
    }

    @Test("A hike keeps its steps, calories and descent under the climb")
    func hikeKeepsItsOtherFigures() {
        #expect(figures(.hiking).secondary.map(\.kind) == [.steps, .calories, .descent])
    }

    @Test("A gym shows no distance at all")
    func gymHasNoDistance() {
        let live = figures(.strength)
        #expect(!live.main.contains { $0.kind == .distance })
        #expect(!live.secondary.contains { $0.kind == .distance })
    }

    @Test("The title says outing, session, pause or saving")
    func headerTitle() {
        #expect(LiveSessionHeader.title(isOuting: true, paused: false).key == "Sortie en cours")
        #expect(LiveSessionHeader.title(isOuting: false, paused: false).key == "Séance en cours")
        #expect(LiveSessionHeader.title(isOuting: true, paused: true).key == "En pause")
        // Stopping is not a pause (#1448).
        #expect(LiveSessionHeader.title(isOuting: true, paused: true, stopping: true).key == "Enregistrement…")
    }
}
