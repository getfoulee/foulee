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
        guard let board = board(activity, legs: legs, power: power) else { return [] }
        return [board.leading.unit, board.trailing.unit]
    }

    private func board(_ activity: SessionActivity, legs: Int = 1, power: Int? = nil) -> WatchBoard? {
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
        return metrics.board(locale: french)
    }

    @Test("Every sport of the catalogue but strength has a board")
    func everySport() {
        for activity in SessionActivity.allCases where activity != .strength {
            #expect(metrics(activity).board(locale: french) != nil, "\(activity)")
        }
        #expect(metrics(.strength).board(locale: french) == nil)
    }

    @Test("A walk alone shows its pace and the kilometres at the top, the cadence in the session's line")
    func walkAlone() throws {
        for activity in [SessionActivity.walking, .running, .indoorRunning] {
            let board = try #require(board(activity))
            #expect([board.leading.unit, board.trailing.unit] == ["allure /km", "km"], "\(activity)")
            #expect(board.trailing.value == .text("3,00"))
            #expect(board.trailing.spoken.hasSuffix("kilomètres"))
            // The top never repeats the session: the cadence takes the
            // kilometres' place below.
            guard case .stepCadence(let cadence) = board.session else {
                Issue.record("\(activity): no cadence in the session's line")
                continue
            }
            #expect(cadence.unit == "pas/min")
            #expect(cadence.value == .text("150"))
        }
    }

    @Test("An average pace says so, a live one does not")
    func averagePace() throws {
        var walk = metrics(.walking)
        #expect(try #require(walk.board(locale: french)).leading.spoken.hasPrefix("allure 5"))
        walk.paceIsAverage = true
        let pace = try #require(walk.board(locale: french)).leading
        #expect(pace.unit == "allure moy. /km")
        #expect(pace.spoken.hasPrefix("allure moyenne 5"))
        var ride = metrics(.cycling)
        ride.paceIsAverage = true
        #expect(try #require(ride.board(locale: french)).leading.unit == "km/h moy.")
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
        #expect(metrics(.cycling).board(locale: french)?.session == .full(distanceUnit: "km"))
        // After a change of sport, a run's session line has its kilometres back.
        #expect(board(.running, legs: 2)?.session == .full(distanceUnit: "km"))
    }

    @Test("After a change of sport, the sport's kilometres say whose they are")
    func sportKilometres() throws {
        #expect(units(.running, legs: 2) == ["allure /km", "km de course"])
        #expect(units(.walking, legs: 2) == ["allure /km", "km de marche"])
        let run = try #require(board(.running, legs: 2))
        // The formatter puts a no-break space before « kilomètre ».
        #expect(run.trailing.spoken.hasSuffix("kilomètre de course"))
    }

    @Test("The cadence is the pedometer's live one, the average without it")
    func liveCadence() throws {
        func cadence(_ metrics: WatchWorkoutMetrics) throws -> WatchBoard.Figure {
            guard case .stepCadence(let cadence) = try #require(metrics.board(locale: french)).session else {
                throw CadenceMissing()
            }
            return cadence
        }
        var walk = metrics(.walking)
        // 3 000 steps over 20 min: an average of 150 steps a minute.
        #expect(try cadence(walk).value == .text("150"))
        walk.legs = [
            WatchWorkoutSegment(
                id: UUID(), activity: .walking, start: .distantPast, end: nil,
                steps: 3_000, distanceMeters: 3_000, activeCalories: 200, liveCadence: 2.9
            )
        ]
        let live = try cadence(walk)
        #expect(live.value == .text("175"))
        #expect(live.spoken == "175 pas par minute")
        // A closed leg keeps no live cadence worth showing.
        walk.legs[0].end = .distantPast
        #expect(try cadence(walk).value == .text("150"))
    }

    private struct CadenceMissing: Error {}

    @Test("A sensor on the bike is named in the header")
    func sensorHeader() {
        var ride = metrics(.cycling)
        ride.power = 186
        #expect(ride.board(locale: french)?.header.hasSuffix("capteur") == true)
    }
}
