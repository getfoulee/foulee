import Foundation
import Testing
@testable import FouleeDomain

/// The figures a finished session shows, chosen by its sport (#902).
@Suite("Session figures")
struct SessionFiguresTests {
    private let start = Date(timeIntervalSinceReferenceDate: 800_000_000)
    private let french = Locale(identifier: "fr_FR")
    private let leg = OutingLeg(outingID: UUID(), index: 0)

    private func session(
        _ activity: RecordedActivity,
        km: Double = 0,
        minutes: Double = 40,
        calories: Int = 0,
        steps: Int = 0,
        climb: Double = 0,
        descent: Double = 0,
        runs: Int? = nil
    ) -> WorkoutSummary {
        WorkoutSummary(
            id: UUID(),
            startedAt: start,
            endedAt: start.addingTimeInterval(minutes * 60),
            durationSeconds: minutes * 60,
            distanceKm: km,
            activeCalories: calories,
            steps: steps,
            elevationMeters: climb,
            descentMeters: descent,
            runs: runs,
            sourceName: "Foulée",
            activity: activity
        )
    }

    private func kinds(_ figures: [SessionFigure]) -> [SessionFigure.Kind] {
        figures.map(\.kind)
    }

    private func set(_ reps: Int?, _ load: Double?, _ exercise: String? = "bench-press") -> StrengthSet {
        StrengthSet(
            exercise: exercise.map(StrengthExerciseID.init(rawValue:)),
            reps: reps,
            loadKilograms: load,
            start: start,
            end: start.addingTimeInterval(30)
        )
    }

    private func effort(_ repetition: Int, seconds: TimeInterval, meters: Double? = nil) -> IntervalStepRecord {
        let begin = start.addingTimeInterval(Double(repetition) * 300)
        return IntervalStepRecord(
            kind: .work,
            repetition: repetition,
            start: begin,
            end: begin.addingTimeInterval(seconds),
            distanceMeters: meters
        )
    }

    @Test("A walk: distance, pace, climb, descent, steps and calories")
    func walk() {
        let figures = SessionFigures.figures(
            of: session(.walking, km: 5, minutes: 50, calories: 210, steps: 6_400, climb: 120, descent: 115),
            locale: french
        )
        #expect(kinds(figures) == [.distance, .pace, .climb, .descent, .steps, .calories])
        #expect(figures.first { $0.kind == .pace }?.value == "10'00\"/km")
        #expect(figures.first { $0.kind == .climb }?.title == "Montée")
        #expect(figures.first { $0.kind == .descent }?.title == "Descente")
    }

    @Test("Nothing is shown at zero: a walk without a climb or steps")
    func zeroLeftOut() {
        let figures = SessionFigures.figures(of: session(.walking, km: 2, minutes: 20), locale: french)
        #expect(kinds(figures) == [.distance, .pace])
    }

    @Test("Steps counted in Santé stand in for the summary's")
    func stepsFromTheDetail() {
        let figures = SessionFigures.figures(of: session(.running, km: 5, minutes: 30), steps: 5_000, locale: french)
        #expect(kinds(figures).contains(.steps))
    }

    @Test("A strength session: its sets, exercises and volume, then its calories; no distance, steps or pace")
    func strength() throws {
        let sets = [set(10, 40), set(10, 40), set(8, 45), set(12, nil, "push-up"), set(nil, nil, nil)]
        let detail = SessionDetail(leg: leg, start: start, strength: StrengthSession(sets: sets))
        let figures = SessionFigures.figures(
            of: session(.strength, calories: 180, steps: 300),
            details: [detail],
            locale: french
        )
        #expect(kinds(figures) == [.sets, .exercises, .volume, .calories])
        #expect(figures.map(\.isContent) == [true, true, true, false])
        #expect(figures[0].text == "5 séries")
        #expect(figures[1].text == "2 exercices")
        let volume = try #require(figures.first { $0.kind == .volume })
        // 10 × 40 + 10 × 40 + 8 × 45: the push-ups and the empty set weigh nothing.
        #expect(volume.value == "1\u{202F}160\u{00A0}kg")
        #expect(StrengthProgress.volumeKilograms(of: sets) == 1_160)
    }

    @Test("A strength session without a detail shows only what Santé has")
    func strengthWithoutDetail() {
        #expect(kinds(SessionFigures.figures(of: session(.strength, calories: 180), locale: french)) == [.calories])
        #expect(SessionFigures.figures(of: session(.yoga), locale: french).isEmpty)
    }

    @Test("Efforts over a distance: « 10 × 400 m », the effort time, the fastest")
    func intervalsOverADistance() throws {
        let steps = (1...10).map { effort($0, seconds: 90 + Double($0), meters: 400 + Double($0)) }
        let detail = SessionDetail(leg: leg, start: start, intervals: steps)
        let figures = SessionFigures.figures(of: session(.running, km: 8, minutes: 50), details: [detail], locale: french)
        #expect(kinds(figures).prefix(3) == [.repetitions, .effortTime, .bestRepetition])
        #expect(figures[0].value == "10\u{00A0}×\u{00A0}400\u{00A0}m")
        #expect(figures[0].spokenValue == "10 répétitions de 400\u{00A0}mètres")
        #expect(figures[2].value == "1\u{00A0}min 31")
    }

    @Test("Efforts over a time: « 8 × 30 s », the longest")
    func intervalsOverATime() throws {
        let steps = (1...8).map { effort($0, seconds: 30, meters: 140 + Double($0)) }
        let detail = SessionDetail(leg: leg, start: start, intervals: steps)
        let figures = SessionFigures.figures(of: session(.running, km: 5, minutes: 30), details: [detail], locale: french)
        #expect(figures[0].value == "8\u{00A0}×\u{00A0}30\u{00A0}s")
        #expect(figures[1].value == "4\u{00A0}min")
        #expect(figures[2].value == "148\u{00A0}m")
    }

    @Test("Efforts of different lengths are counted, not named")
    func intervalsOpen() {
        let steps = [effort(1, seconds: 40), effort(2, seconds: 75)]
        #expect(SessionFigures.sharedGoal(of: steps) == nil)
        let figures = SessionFigures.intervals(steps, locale: french)
        #expect(figures.map(\.text) == ["2 répétitions", "1\u{00A0}min 55 d'effort"])
    }

    @Test("A ride: its speed in km/h, never a pace, and no steps")
    func ride() {
        let figures = SessionFigures.figures(
            of: session(.cycling, km: 30, minutes: 60, calories: 500, steps: 20, climb: 300),
            locale: french
        )
        #expect(kinds(figures) == [.distance, .speed, .climb, .calories])
        #expect(figures[1].value == "30\u{00A0}km/h")
    }

    @Test("A swim: metres and a pace per 100 m, in the pool and in open water")
    func swim() {
        for activity in [RecordedActivity.poolSwimming, .openWaterSwimming] {
            let figures = SessionFigures.figures(of: session(activity, km: 1.5, minutes: 30), locale: french)
            #expect(kinds(figures) == [.distance, .swimPace])
            #expect(figures[0].value == "1\u{202F}500\u{00A0}m")
            #expect(figures[1].value == "2'00\"/100\u{00A0}m")
        }
    }

    @Test("A sport that goes nowhere has no distance, whatever Santé says")
    func indoorTraining() {
        for activity in [RecordedActivity.hiit, .yoga, .rowing, .elliptical] {
            let figures = SessionFigures.figures(of: session(activity, km: 0.5, calories: 120, steps: 400, climb: 10), locale: french)
            #expect(kinds(figures) == [.calories])
        }
    }

    @Test("A sport Foulée cannot name is shown as a walk would be")
    func unnamed() {
        let figures = SessionFigures.figures(of: session(.other, km: 3, minutes: 30, steps: 4_000), locale: french)
        #expect(kinds(figures) == [.distance, .pace, .steps])
    }

    @Test("Every sport is answered from its descriptor alone")
    func everySport() {
        for sport in SportID.allCases {
            let figures = SessionFigures.figures(of: session(RecordedActivity(sport: sport), km: 10, minutes: 60, calories: 100))
            #expect(kinds(figures).contains(.distance) == sport.descriptor.measuresDistance)
            #expect(kinds(figures).contains(.pace) == (sport.descriptor.speedDisplay == .pace))
            #expect(kinds(figures).contains(.speed) == (sport.descriptor.speedDisplay == .speed && sport.descriptor.measuresDistance))
        }
    }

    @Test("A ride: its top speed beside its average, when the route has one above it")
    func rideTopSpeed() {
        let ride = session(.cycling, km: 30, minutes: 60)
        let figures = SessionFigures.figures(of: ride, maxSpeedKmh: 52.4, locale: french)
        #expect(kinds(figures) == [.distance, .speed, .maxSpeed])
        #expect(figures[2].value == "52\u{00A0}km/h")
        #expect(figures[2].text == "max 52\u{00A0}km/h")
        #expect(!kinds(SessionFigures.figures(of: ride, maxSpeedKmh: 20, locale: french)).contains(.maxSpeed))
        // A run has a pace, never a top speed.
        #expect(!kinds(SessionFigures.figures(of: session(.running, km: 10, minutes: 50), maxSpeedKmh: 20)).contains(.maxSpeed))
    }

    @Test("A day on skis: speed, runs, then the climb and the descent")
    func ski() {
        let figures = SessionFigures.figures(
            of: session(.downhillSkiing, km: 25, minutes: 120, descent: 2_400, runs: 8),
            locale: french
        )
        #expect(kinds(figures) == [.distance, .speed, .runs, .descent])
        #expect(figures[2].text == "8 descentes")
        // Cross-country skiing counts none, whatever the workout says.
        #expect(!kinds(SessionFigures.figures(of: session(.crossCountrySkiing, km: 10, runs: 3))).contains(.runs))
    }

    @Test("A swim's pace per 100 m, in the pool too, as the watch's summary writes it")
    func swimSpeedDisplay() {
        #expect(SportID.poolSwimming.descriptor.summarySpeedDisplay == .per100m)
        #expect(SportID.openWaterSwimming.descriptor.summarySpeedDisplay == .per100m)
        #expect(SportID.cycling.descriptor.summarySpeedDisplay == .speed)
        #expect(SportID.running.descriptor.summarySpeedDisplay == .pace)
    }

    @Test("The detail's grid says only what its hero has not (#1312)")
    func remainingLeavesTheHeadlineOut() {
        let walk = session(.walking, km: 5, minutes: 50, calories: 210, steps: 6_400, climb: 120, descent: 115)
        #expect(kinds(SessionFigures.headline(of: walk, locale: french)) == [.distance, .climb, .descent])
        #expect(kinds(SessionFigures.remaining(of: walk, locale: french)) == [.pace, .steps, .calories])
    }

    @Test("A strength session's grid repeats neither its sets nor its calories (#1312)")
    func remainingForStrength() {
        let detail = SessionDetail(leg: leg, start: start, strength: StrengthSession(sets: [set(10, 40), set(8, 45)]))
        let gym = session(.strength, calories: 180)
        #expect(SessionFigures.remaining(of: gym, details: [detail], locale: french).isEmpty)
        #expect(SessionFigures.remaining(of: session(.yoga, calories: 90), locale: french).isEmpty)
    }
}

/// The line of the Bilan (#905).
@Suite("Session headline")
struct SessionHeadlineTests {
    private let start = Date(timeIntervalSinceReferenceDate: 800_000_000)
    private let french = Locale(identifier: "fr_FR")

    private func session(_ activity: RecordedActivity, km: Double = 0, calories: Int = 0, climb: Double = 0) -> WorkoutSummary {
        WorkoutSummary(
            id: UUID(),
            startedAt: start,
            endedAt: start.addingTimeInterval(3_600),
            durationSeconds: 3_600,
            distanceKm: km,
            activeCalories: calories,
            steps: 8_000,
            elevationMeters: climb,
            descentMeters: climb,
            sourceName: "Foulée",
            activity: activity
        )
    }

    @Test("A strength session's line: its sets and its volume, never « 0,0 km »")
    func strength() {
        let sets = (0..<18).map { _ in
            StrengthSet(exercise: StrengthExerciseID(rawValue: "squat"), reps: 10, loadKilograms: 20, start: start, end: start)
        }
        let detail = SessionDetail(leg: OutingLeg(outingID: UUID(), index: 0), start: start, strength: StrengthSession(sets: sets))
        let line = SessionFigures.headline(of: session(.strength, calories: 210), details: [detail], locale: french)
        #expect(line.map(\.text) == ["18 séries", "3\u{202F}600\u{00A0}kg", "210 kcal"])
    }

    @Test("A walk's line: the distance and the climb, not the pace or the steps")
    func walk() {
        let line = SessionFigures.headline(of: session(.walking, km: 6, calories: 200, climb: 120), locale: french)
        #expect(line.map(\.kind) == [.distance, .climb, .descent])
        #expect(line.first?.text == "6,0 km")
    }

    @Test("A ride's line says its speed; a yoga session's only its calories")
    func others() {
        let ride = SessionFigures.headline(of: session(.cycling, km: 30, calories: 500), locale: french)
        #expect(ride.map(\.kind) == [.distance, .speed, .calories])
        let yoga = SessionFigures.headline(of: session(.yoga, km: 0, calories: 90), locale: french)
        #expect(yoga.map(\.kind) == [.calories])
    }
}

/// The top speed a route's GPS fixes say (#904).
@Suite("Route speed")
struct RouteSpeedTests {
    private func readings(_ speeds: [Double], accuracy: Double = 0.5) -> [RouteSpeed.Reading] {
        speeds.map { RouteSpeed.Reading(speed: $0, accuracy: accuracy) }
    }

    @Test("The top speed held over three fixes, in km/h")
    func held() throws {
        let top = try #require(RouteSpeed.maximumKmh(of: readings([5, 10, 10, 10, 6])))
        #expect(abs(top - 36) < 0.001)
    }

    @Test("One fix off the mark is never the top speed")
    func spike() throws {
        let top = try #require(RouteSpeed.maximumKmh(of: readings([5, 5, 40, 5, 5])))
        #expect(abs(top - 18) < 0.001)
    }

    @Test("Fixes without a speed, or unsure of it, are left out")
    func unsure() {
        #expect(RouteSpeed.maximumKmh(of: readings([-1, -1, -1])) == nil)
        #expect(RouteSpeed.maximumKmh(of: readings([10, 10, 10], accuracy: 5)) == nil)
        #expect(RouteSpeed.maximumKmh(of: readings([10, 10, 10], accuracy: -1)) == nil)
        #expect(RouteSpeed.maximumKmh(of: readings([10, 10])) == nil)
    }
}
