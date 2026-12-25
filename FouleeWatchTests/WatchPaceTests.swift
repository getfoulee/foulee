import FouleeDomain
import Foundation
import Testing

/// How a pace words itself (issue #276): the division of a distance by a
/// duration, and the cases where the honest answer is to say nothing.
@Suite("Pace")
struct WatchPaceTests {
    // MARK: - Pace

    @Test("Ten minutes over a kilometre and a half reads as 6'40\"/km")
    func paceDivides() {
        #expect(TimeInterval(600).paceText(overKm: 1.5) == "6'40\"/km")
    }

    @Test("A pace is stated to the second, not rounded to the minute")
    func paceKeepsSeconds() {
        // 457.8 s/km, the seeded run leg, to the nearest second.
        #expect(TimeInterval(380).paceText(overKm: 0.83) == "7'38\"/km")
    }

    /// A leg can be as short as 15 s (`GaitTracking.minimumLegDuration`).
    /// Dividing twenty paces of a GPS-less distance estimate produces a figure
    /// that looks precise and is not, so below 50 m there is no pace to state.
    @Test("Under fifty metres there is no pace to state", arguments: [0.0, 0.01, 0.049])
    func noPaceUnderFiftyMetres(km: Double) {
        #expect(TimeInterval(15).paceText(overKm: km) == nil)
    }

    @Test("A duration of zero has no pace either")
    func noPaceWithoutTime() {
        #expect(TimeInterval(0).paceText(overKm: 1) == nil)
    }

    /// Not a pace — a pause somebody forgot to end.
    @Test("An absurdly slow pace is withheld rather than printed")
    func absurdPaceIsWithheld() {
        #expect(TimeInterval(99 * 60) .paceText(overKm: 1) == nil)
        #expect(TimeInterval(99 * 60 - 1).paceText(overKm: 1) != nil)
    }
}

/// Steps per minute (issue #302).
///
/// HealthKit has nothing to offer here — the only identifier carrying the word
/// is `cyclingCadence` — so dividing the step count is not a fallback but the
/// only road.
@Suite("Cadence")
struct CadenceTests {
    @Test("A brisk walk reads around a hundred and twenty")
    func aWalkReadsAsAWalk() {
        // 1 435 pas en 724 s — la jambe de marche de la graine.
        #expect(cadenceText(steps: 1_435, over: 724) == "120\u{00A0}pas/min")
    }

    @Test("A run reads around a hundred and sixty-five")
    func aRunReadsAsARun() {
        #expect(cadenceText(steps: 1_045, over: 380) == "165\u{00A0}pas/min")
    }

    /// Rounded to five: over a short stretch the step counter's own
    /// quantisation is worth a dozen or so steps a minute on its own, and a
    /// figure stated to the step would be showing that and calling it cadence.
    @Test("The figure is rounded to five", arguments: [
        (600, 300.0, "120\u{00A0}pas/min"),   // 120 exactly
        (611, 300.0, "120\u{00A0}pas/min"),   // 122,2 → 120
        (620, 300.0, "125\u{00A0}pas/min")    // 124 → 125
    ])
    func roundedToFive(steps: Int, elapsed: TimeInterval, expected: String) {
        #expect(cadenceText(steps: steps, over: elapsed) == expected)
    }

    /// Nothing under ten seconds, and nothing without steps. A leg in flight
    /// starts at zero of both.
    @Test("Too short or too still says nothing", arguments: [
        (100, 9.0),
        (0, 600.0),
        (0, 0.0)
    ])
    func nothingToDivide(steps: Int, elapsed: TimeInterval) {
        #expect(cadenceText(steps: steps, over: elapsed) == nil)
    }

    // MARK: - The pedometer's live cadence (issue #331)

    @Test("A measured cadence is stated per minute, rounded to five", arguments: [
        (2.0, "120\u{00A0}pas/min"),
        (2.75, "165\u{00A0}pas/min"),
        (2.79, "165\u{00A0}pas/min")   // 167,4 → 165
    ])
    func aMeasuredCadenceIsWorded(stepsPerSecond: Double, expected: String) {
        #expect(cadenceText(stepsPerSecond: stepsPerSecond) == expected)
    }

    @Test("No rhythm says nothing")
    func noRhythmNoFigure() {
        #expect(cadenceText(stepsPerSecond: 0) == nil)
        #expect(cadenceText(stepsPerSecond: -1) == nil)
    }

    /// `Int(_:)` traps on these: a figure the system got wrong must cost the
    /// line, never the outing (issue #338).
    @Test("A cadence that is not a number says nothing", arguments: [Double.infinity, .nan])
    func aNonFiniteCadenceSaysNothing(stepsPerSecond: Double) {
        #expect(cadenceText(stepsPerSecond: stepsPerSecond) == nil)
    }
}
