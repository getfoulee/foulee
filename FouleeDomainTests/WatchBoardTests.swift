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

    private func board(_ activity: SessionActivity, legs: Int = 1, power: Int? = nil, locale: Locale? = nil) -> WatchBoard? {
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
        return metrics.board(locale: locale ?? french)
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

    // MARK: - The region's units (#1671)

    private let american = Locale(identifier: "en_US")
    private let british = Locale(identifier: "en_GB")

    /// 3 km at 5'30"/km: 1.86 mi at 8'51"/mi.
    @Test("In an American region a walk reads its pace per mile and its miles")
    func walkInMiles() throws {
        let board = try #require(metrics(.walking).board(locale: american))
        #expect(board.leading.unit == "pace /mi")
        #expect(board.leading.value == .text("8'51\""))
        #expect(plain(board.leading.spoken) == "pace 8 minutes, 51 seconds per mile")
        #expect(board.trailing.unit == "mi")
        #expect(board.trailing.value == .text("1.86"))
        #expect(plain(board.trailing.spoken) == "1.9 miles")
    }

    @Test("An average pace and an average speed name the region's unit")
    func averagesInMiles() throws {
        var walk = metrics(.walking)
        walk.paceIsAverage = true
        #expect(try #require(walk.board(locale: american)).leading.unit == "avg pace /mi")
        var ride = metrics(.cycling)
        // 10.9 km/h: 6.8 mph.
        let live = try #require(ride.board(locale: american)).leading
        #expect(live.unit == "mph")
        #expect(live.value == .text("7"))
        #expect(live.spoken == "7 miles per hour")
        ride.paceIsAverage = true
        #expect(try #require(ride.board(locale: american)).leading.unit == "avg mph")
    }

    /// 376 m up, 376 m down: 1 234 ft.
    @Test("A climb and a descent read in feet")
    func climbInFeet() throws {
        var hike = metrics(.hiking)
        hike.climbMeters = 376
        let climb = try #require(hike.board(locale: american)).leading
        #expect(climb.unit == "ft climbed")
        #expect(climb.value == .text("1234"))
        #expect(climb.spoken == "1,234 feet up")
        var ski = metrics(.downhillSkiing)
        ski.descentMeters = 376
        let descent = try #require(ski.board(locale: american)).trailing
        #expect(descent.unit == "ft descended")
        #expect(descent.value == .text("1,234"))
        // In metres, what it was.
        #expect(try #require(hike.board(locale: french)).leading.value == .text("376"))
        #expect(try #require(hike.board(locale: french)).leading.unit == "m de montée")
    }

    @Test("A sport's own distance after a change of sport names the unit and the sport")
    func sportMiles() throws {
        let board = try #require(board(.walking, legs: 2, locale: american))
        #expect(board.trailing.unit == "mi walking")
        #expect(board.trailing.value == .text("0.93"))
        #expect(plain(board.trailing.spoken) == "0.9 miles walking")
    }

    @Test("The session's distance is in the region's unit, a pool's stays in metres")
    func sessionUnit() {
        #expect(metrics(.cycling).board(locale: american)?.session == .full(distanceUnit: "mi"))
        #expect(metrics(.cycling).board(locale: british)?.session == .full(distanceUnit: "mi"))
        #expect(metrics(.poolSwimming).board(locale: american)?.session == .full(distanceUnit: "m"))
    }

    @Test("A swim's pace stays per 100 m in an American region")
    func poolPaceStaysMetric() throws {
        var swim = metrics(.openWaterSwimming)
        swim.recentPaceSecondsPerKm = 1_255
        let pace = try #require(swim.board(locale: american)).leading
        #expect(pace.unit == "/100 m")
        #expect(pace.value == .text("2'06\""))
    }

    /// What a 40 mm watch has to hold at most: a marathon, a slow walk's
    /// pace, a mountain's climb. The figures stay as short as their metric
    /// ones, the labels use the short symbols.
    @Test("The longest plausible figures stay short")
    func longestFigures() throws {
        let expected = [
            (french, ["42,20", "km", "20'54\"", "allure /km", "1234", "m de montée"]),
            (american, ["26.22", "mi", "33'38\"", "pace /mi", "4049", "ft climbed"])
        ]
        for (locale, texts) in expected {
            var walk = metrics(.walking)
            walk.distanceMeters = 42_195
            walk.recentPaceSecondsPerKm = 1_254
            let board = try #require(walk.board(locale: locale))
            var hike = metrics(.hiking)
            hike.climbMeters = 1_234
            let climb = try #require(hike.board(locale: locale)).leading
            let figures = [board.trailing, board.leading, climb]
            #expect(figures.flatMap { [text($0.value), $0.unit] } == texts, "\(locale.identifier)")
            // No longer than six characters, whatever the unit.
            #expect(figures.allSatisfy { text($0.value).count <= 6 }, "\(locale.identifier)")
        }
    }

    private func text(_ value: WatchBoardValue) -> String {
        if case .text(let text) = value { text } else { "" }
    }

    /// 12'59"/mi, the pace of a walk at 3 mph, fits like 12'59"/km.
    @Test("A pace of 12'59\" a mile is written like one a kilometre")
    func slowMilePace() throws {
        var walk = metrics(.walking)
        walk.recentPaceSecondsPerKm = 779 / 1.609_344
        #expect(try #require(walk.board(locale: american)).leading.value == .text("12'59\""))
    }
}
