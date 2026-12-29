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
        lastFixElapsed: TimeInterval? = 595,
        units: UnitSystem = .metric
    ) -> LiveFigures {
        let session = SessionRecord(
            startedAt: Self.start,
            elapsed: elapsed,
            steps: 1_500,
            distanceMeters: 2_000,
            elevationGainMeters: 40,
            activity: activity
        )
        return LiveFigures(session: session, recentPace: recentPace, lastFixElapsed: lastFixElapsed, units: units)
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

    @Test("A paired sensor adds the heart rate, and without one there is no dash for it")
    func heartRateNeedsASensor() throws {
        #expect(!figures(.running).secondary.contains { $0.kind == .heartRate })
        let session = SessionRecord(startedAt: Self.start, elapsed: 600, activity: .strength)
        let measured = LiveFigures(session: session, recentPace: nil, lastFixElapsed: nil, heartRate: 142)
        let figure = try #require(measured.secondary.first { $0.kind == .heartRate })
        #expect(figure.value == "142")
        #expect(figure.caption == "bpm")
        #expect(figure.spoken == "142 battements par minute")
    }

    @Test("A foot pod adds the cadence and the power it states")
    func footPodFigures() {
        var stride = RunningSensorReading()
        stride.take(movement: Data([0, 0, 3, 82]), at: Self.start)
        let session = SessionRecord(startedAt: Self.start, elapsed: 600, activity: .running)
        func kinds() -> [LiveFigure.Kind] {
            LiveFigures(session: session, recentPace: 335, lastFixElapsed: nil, stride: stride).secondary.map(\.kind)
        }
        #expect(kinds().contains(.cadence))
        #expect(!kinds().contains(.power))
        stride.take(power: Data([0, 0, 250, 0]), at: Self.start)
        #expect(kinds().contains(.power))
    }

    @Test("In kilometres, each figure names its unit in its caption")
    func metricCaptions() throws {
        let run = figures(.running)
        #expect(run.main.map(\.value) == ["5'00\"", "2,00"])
        #expect(run.main.map(\.caption) == ["Allure · min/km", "Distance · km"])
        #expect(try #require(figures(.cycling).main.first).caption == "Vitesse · km/h")
        let climb = try #require(figures(.hiking).main.first)
        #expect(climb.value == "40")
        #expect(climb.caption == "Montée · m")
        #expect(climb.spoken == "40 mètres de montée")
    }

    /// 2 km at 5'00"/km with 40 m of climb: 1.24 mi at 8'03"/mi, 131 ft.
    @Test("In an American region, the same outing reads in miles, mph and feet")
    func americanFigures() throws {
        let run = figures(.running, units: .us)
        #expect(run.main.map(\.value) == ["8'03\"", "1,24"])
        #expect(run.main.map(\.caption) == ["Allure · min/mi", "Distance · mi"])
        #expect(run.main.first?.spoken == spokenPaceText(secondsPerKm: 300, units: .us))
        let speed = try #require(figures(.cycling, units: .us).main.first)
        #expect(speed.value == "7")
        #expect(speed.caption == "Vitesse · mph")
        let climb = try #require(figures(.hiking, units: .us).main.first)
        #expect(climb.value == "131")
        #expect(climb.caption == "Montée · ft")
        #expect(climb.spoken == "131 pieds de montée")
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

    // MARK: - An outing mirrored from a watch (#1590)

    private func mirrored(
        _ activity: SessionActivity,
        device: MirroredDevice = .appleWatch,
        distanceMeters: Double = 2_000,
        heartRate: Int? = 128
    ) -> LiveFigures {
        let snapshot = SessionSnapshot(
            sentAt: Self.start.addingTimeInterval(600),
            outingStartedAt: Self.start,
            activity: activity,
            phase: .active,
            steps: 1_500,
            distanceMeters: distanceMeters,
            activeCalories: 90,
            heartRate: heartRate,
            heartRateZone: 2,
            climbMeters: 40,
            descentMeters: 35
        )
        return LiveFigures(snapshot: snapshot, device: device)
    }

    @Test("A mirrored outing puts the same two figures first as the iPhone's own", arguments: [
        (SessionActivity.running, [LiveFigure.Kind.pace, .distance]),
        (.walking, [.pace, .distance]),
        (.cycling, [.speed, .distance]),
        (.hiking, [.climb, .distance]),
        (.strength, [.calories]),
        (.yoga, [.calories]),
        (.poolSwimming, [.calories, .distance])
    ])
    func mirroredMainFiguresFollowTheSport(activity: SessionActivity, kinds: [LiveFigure.Kind]) {
        #expect(mirrored(activity).main.map(\.kind) == kinds)
    }

    @Test("A sport without steps or kilometres shows neither, mirrored", arguments: [SessionActivity.strength, .yoga])
    func mirroredGymShowsNoStepsNorDistance(activity: SessionActivity) {
        let figures = mirrored(activity, distanceMeters: 0)
        let kinds = (figures.main + figures.secondary).map(\.kind)
        #expect(!kinds.contains(.steps))
        #expect(!kinds.contains(.distance))
        #expect(kinds.contains(.heartRate))
    }

    @Test("A mirrored run reads the outing's average pace, and says it is one")
    func mirroredPaceIsTheAverage() throws {
        let pace = try #require(mirrored(.running).main.first)
        // 2 km in 10 minutes.
        #expect(pace.value == "5'00\"")
        #expect(pace.caption == "Allure moyenne · min/km")
    }

    @Test("Without a distance yet, a mirrored pace is a dash, never a placeholder that waits for the GPS")
    func mirroredPaceWithoutDistance() throws {
        let pace = try #require(mirrored(.running, distanceMeters: 0).main.first)
        #expect(pace.value == unknownFigureText)
        #expect(!pace.isPlaceholder)
    }

    @Test("The watch's calories are measured, not estimated")
    func mirroredCaloriesAreTheWatchs() throws {
        let calories = try #require(mirrored(.strength).main.first)
        #expect(calories.value == "90")
        #expect(calories.caption == "kcal")
    }

    @Test("The heart rate and its zone come with a mirrored outing; a dash before the first reading")
    func mirroredHeartRate() throws {
        let rate = try #require(mirrored(.running).secondary.first { $0.kind == .heartRate })
        #expect(rate.value == "128")
        #expect(rate.caption == "bpm · Z2")
        let none = try #require(mirrored(.running, heartRate: nil).secondary.first { $0.kind == .heartRate })
        #expect(none.value == unknownFigureText)
    }

    @Test("A Garmin states neither calories nor climb: none are drawn as measured")
    func garminStatesNoCaloriesNorClimb() throws {
        let run = mirrored(.running, device: .garmin)
        #expect(!run.secondary.map(\.kind).contains(.calories))
        #expect(!run.secondary.map(\.kind).contains(.climb))
        #expect(!run.secondary.map(\.kind).contains(.descent))
        let gym = try #require(mirrored(.strength, device: .garmin).main.first)
        #expect(gym.value == unknownFigureText)
        let hike = try #require(mirrored(.hiking, device: .garmin).main.first)
        #expect(hike.value == unknownFigureText)
    }

    @Test("The iPhone's own outing carries no heart rate")
    func ownOutingHasNoHeartRate() {
        #expect(!figures(.running).secondary.map(\.kind).contains(.heartRate))
    }
}
