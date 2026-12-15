import FouleeDomain
import Foundation
import Testing

/// The board's two figures and its session block, for every sport (#1228).
@Suite("Watch board")
struct WatchBoardTests {
    private let french = Locale(identifier: "fr_FR")

    private func metrics(_ activity: SessionActivity, legs: Int = 1) -> WatchWorkoutMetrics {
        var metrics = WatchWorkoutMetrics(elapsed: 1_200, steps: 3_000, distanceMeters: 3_000, activeCalories: 200, heartRate: 140)
        metrics.activity = activity
        metrics.recentPaceSecondsPerKm = 330
        if legs > 1 {
            metrics.activityTotals = WatchActivityTotals(elapsed: 600, distanceMeters: 1_500)
        }
        return metrics
    }

    private func units(_ activity: SessionActivity, legs: Int = 1, power: Int? = nil) -> [String] {
        var metrics = metrics(activity, legs: legs)
        metrics.power = power
        if legs > 1 {
            metrics.legs = (0..<legs).map { _ in
                WatchWorkoutSegment(
                    id: UUID(), activity: activity, start: .distantPast, end: .distantPast,
                    steps: 0, distanceMeters: 0, activeCalories: 0
                )
            }
        }
        guard let board = metrics.board(locale: french) else { return [] }
        return [board.leading.unit, board.trailing.unit]
    }

    @Test("Every sport of the catalogue but strength has a board")
    func everySport() {
        for activity in SessionActivity.allCases where activity != .strength {
            #expect(metrics(activity).board(locale: french) != nil, "\(activity)")
        }
        #expect(metrics(.strength).board(locale: french) == nil)
    }

    @Test("A walk alone shows its pace and cadence, never the session's kilometres")
    func walkAlone() {
        #expect(units(.walking) == ["allure /km", "pas/min"])
        #expect(units(.indoorRunning) == ["allure /km", "pas/min"])
    }

    @Test("Each sport's two figures follow the table")
    func table() {
        #expect(units(.hiking) == ["m de montée", "allure /km"])
        #expect(units(.trailRunning) == ["m de montée", "allure /km"])
        #expect(units(.cycling) == ["km/h", "m de montée"])
        #expect(units(.cycling, power: 186) == ["km/h", "watts"])
        #expect(units(.indoorCycling) == ["watts", "tr/min"])
        #expect(units(.poolSwimming) == ["longueurs", "SWOLF"])
        #expect(units(.openWaterSwimming) == ["/100 m", "mouvements"])
        #expect(units(.downhillSkiing) == ["descentes", "m de descente"])
        #expect(units(.snowboarding) == ["descentes", "m de descente"])
        #expect(units(.crossCountrySkiing) == ["km/h", "m de montée"])
        for activity in [SessionActivity.hiit, .yoga, .rowing, .elliptical] {
            #expect(units(activity) == ["durée", "kcal"], "\(activity)")
        }
    }

    @Test("Training without distance keeps only the heart rate below")
    func heartRateOnly() {
        #expect(metrics(.yoga).board(locale: french)?.session == .heartRateOnly)
        #expect(metrics(.poolSwimming).board(locale: french)?.session == .full(distanceUnit: "m"))
        #expect(metrics(.running).board(locale: french)?.session == .full(distanceUnit: "km"))
    }

    @Test("A sensor on the bike is named in the header")
    func sensorHeader() {
        var ride = metrics(.cycling)
        ride.power = 186
        #expect(ride.board(locale: french)?.header.hasSuffix("capteur") == true)
    }
}
