import FouleeDomain
import FouleeLiveActivityModel
import Foundation
import Testing

/// What the Lock Screen names a session while it runs (#225): the title and
/// the glyph of a given attributes value. That `ActiveSessionStore` builds
/// that value off the session's own activity is covered next door
/// (`ActiveSessionStoreTests.liveActivityCarriesTheStartedActivity`), and its
/// decoding in `SessionActivityAttributesTests`. The views that read it back
/// are drawn in `LiveActivitySnapshotTests`.
@Suite("Live Activity titles")
struct SessionActivityTitleTests {
    @Test("A run announces itself as a run")
    func runReadsAsRun() {
        let attributes = SessionActivityAttributes(goalMinutes: 20, activity: .running)

        #expect(attributes.title(isPaused: false) == "Ta course")
        #expect(attributes.title(isPaused: true) == "Ta course · En pause")
        // The literal, not `ActivityGlyph.run`: comparing against the same
        // constant the implementation reads would hold for any symbol name,
        // including the walking figure this issue exists to stop showing.
        #expect(attributes.glyph == "figure.run")
    }

    @Test("A walk announces itself as a walk")
    func walkReadsAsWalk() {
        let attributes = SessionActivityAttributes(goalMinutes: 20, activity: .walking)

        #expect(attributes.title(isPaused: false) == "Ta marche")
        #expect(attributes.title(isPaused: true) == "Ta marche · En pause")
        #expect(attributes.glyph == "figure.walk")
    }

    @Test("An activity the payload never named stays neutral, as #222 left it")
    func unnamedActivityStaysNeutral() {
        let attributes = SessionActivityAttributes(goalMinutes: 20, activity: nil)

        // Deliberately not « Ta marche »: a mirrored outing names no sport,
        // and may well be a run.
        #expect(attributes.title(isPaused: false) == "Ta séance")
        #expect(attributes.title(isPaused: true) == "Ta séance · En pause")
        #expect(attributes.glyph == "figure.mixed.cardio")
    }

    @Test("Two activities, two distinct titles and two distinct glyphs")
    func theTwoActivitiesNeverCollide() {
        let walk = SessionActivityAttributes(goalMinutes: 20, activity: .walking)
        let run = SessionActivityAttributes(goalMinutes: 20, activity: .running)
        let unknown = SessionActivityAttributes(goalMinutes: 20, activity: nil)

        #expect(Set([walk.glyph, run.glyph, unknown.glyph]).count == 3)
        #expect(
            Set([
                walk.title(isPaused: false),
                run.title(isPaused: false),
                unknown.title(isPaused: false)
            ]).count == 3
        )
    }
}

/// The climb on the Lock Screen (issue #576).
@Suite("Live Activity state — climb")
struct SessionStateClimbTests {
    @Test("A state written before the climb decodes, with none to draw")
    func legacyStateDecodes() throws {
        let legacy = Data("""
        {"timerBasis": 0, "elapsed": 600, "steps": 1200, "distanceKm": 2.5, "activeCalories": 140}
        """.utf8)
        let state = try JSONDecoder().decode(SessionActivityState.self, from: legacy)
        #expect(state.steps == 1_200)
        #expect(state.elevation == nil)
    }

    @Test("A measured climb and descent read « ↑ 120 m · ↓ 115 m », a flat outing nothing")
    func elevationText() {
        var state = SessionActivityState(
            timerBasis: .distantPast, pausedAt: nil, elapsed: 0,
            steps: 0, distanceKm: 0, activeCalories: 0,
            climbMeters: 120, descentMeters: 115
        )
        #expect(state.elevation?.text == "↑ 120 m · ↓ 115 m")
        state.climbMeters = 0
        state.descentMeters = 0.4
        #expect(state.elevation?.text == nil)
    }
}
