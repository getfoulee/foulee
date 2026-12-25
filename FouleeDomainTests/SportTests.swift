import Foundation
import Testing
@testable import FouleeDomain

/// A sport is data (#720): these pin the walk and run descriptors to what the
/// app did before they existed, and demand every sport's answers.
@Suite("Sport")
struct SportTests {
    @Test("Raw values never change: they are stored and sent", arguments: SportID.allCases)
    func rawValuesAreStable(sport: SportID) {
        let expected: [SportID: String] = [
            .walking: "walking", .running: "running", .hiking: "hiking", .trailRunning: "trailRunning",
            .strength: "strength", .hiit: "hiit", .yoga: "yoga",
            .rowing: "rowing", .elliptical: "elliptical", .indoorRunning: "indoorRunning",
            .cycling: "cycling", .indoorCycling: "indoorCycling", .poolSwimming: "poolSwimming",
            .openWaterSwimming: "openWaterSwimming", .triathlon: "triathlon",
            .downhillSkiing: "downhillSkiing", .crossCountrySkiing: "crossCountrySkiing", .snowboarding: "snowboarding",
        ]
        #expect(sport.rawValue == expected[sport])
        #expect(sport.descriptor.id == sport)
    }

    @Test("The water, the snow and the triathlon are marked « Bêta », and nothing else")
    func betaSports() {
        #expect(Set(SportID.allCases.filter(\.isBeta)) == [
            .poolSwimming, .openWaterSwimming, .triathlon, .downhillSkiing, .crossCountrySkiing, .snowboarding
        ])
    }

    @Test("Every sport has a label and a glyph of its own")
    func everySportIsDistinct() {
        let descriptors = SportID.allCases.map(\.descriptor)
        #expect(Set(descriptors.map(\.label)).count == descriptors.count)
        #expect(Set(descriptors.map(\.glyph)).count == descriptors.count)
        #expect(descriptors.allSatisfy { !$0.label.isEmpty })
    }

    @Test("A workout reads back as its sport through its type and Foulée's tag", arguments: SportID.allCases)
    func healthKitRoundTrip(sport: SportID) throws {
        let raw = sport.descriptor.healthKitActivityRawValue
        let tag = try #require(sport.workoutMetadata[FouleeWorkoutMetadata.sport] as? String)
        #expect(SportID(healthKitActivityRawValue: raw, tag: tag) == sport)
    }

    @Test("A trail is a run in Santé: without Foulée's tag it reads as a run")
    func trailWithoutTagIsARun() {
        #expect(SportID.trailRunning.descriptor.healthKitActivityRawValue == SportID.running.descriptor.healthKitActivityRawValue)
        #expect(SportID(healthKitActivityRawValue: 37) == .running)
        #expect(SportID(healthKitActivityRawValue: 37, tag: nil) == .running)
        // Another app's tag, or one naming a sport of another type, is ignored.
        #expect(SportID(healthKitActivityRawValue: 37, tag: "curling") == .running)
        #expect(SportID(healthKitActivityRawValue: 37, tag: "hiking") == .running)
    }

    @Test("A treadmill run is a run in Santé: without Foulée's tag it reads as a run")
    func treadmillWithoutTagIsARun() {
        #expect(SportID.indoorRunning.descriptor.healthKitActivityRawValue == SportID.running.descriptor.healthKitActivityRawValue)
        #expect(SportID(healthKitActivityRawValue: 37, tag: "indoorRunning") == .indoorRunning)
        #expect(SportID(healthKitActivityRawValue: 37, tag: nil) == .running)
    }

    @Test("Every other sport has a HealthKit type of its own")
    func healthKitTypesAreDistinctButForTrail() {
        let tagged: Set<SportID> = [.trailRunning, .indoorRunning, .indoorCycling, .openWaterSwimming]
        let plain = SportID.allCases.filter { !tagged.contains($0) }.map(\.descriptor.healthKitActivityRawValue)
        #expect(Set(plain).count == plain.count)
        for sport in SportID.allCases where !tagged.contains(sport) {
            #expect(SportID(healthKitActivityRawValue: sport.descriptor.healthKitActivityRawValue) == sport)
        }
    }

    @Test("An unknown HealthKit type is no sport")
    func unknownHealthKitType() {
        #expect(SportID(healthKitActivityRawValue: 9) == nil) // climbing
    }

    @Test("Every sport has everything a session needs", arguments: SportID.allCases)
    func sportsAreComplete(sport: SportID) {
        let descriptor = sport.descriptor
        #expect(descriptor.sessionTitle != nil)
        // Priced by the step, or by the minute for a sport without steps.
        #expect((descriptor.kcalPerStep ?? descriptor.kcalPerMinute) != nil)
        #expect(SessionActivity(sport: sport)?.sport == sport)
    }

    @Test("Walk and run keep the figures the app used before the descriptors")
    func walkAndRunUnchanged() {
        #expect(SessionActivity.walking.label == kitText("Marche"))
        #expect(SessionActivity.running.label == kitText("Course"))
        #expect(SessionActivity.walking.sessionTitle == kitText("Ta marche"))
        #expect(SessionActivity.running.sessionTitle == kitText("Ta course"))
        #expect(SessionActivity.walking.icon == ActivityGlyph.walk)
        #expect(SessionActivity.running.icon == ActivityGlyph.run)
        #expect(SessionActivity.walking.kcalPerStep == 0.04)
        #expect(SessionActivity.running.kcalPerStep == 0.09)
        for descriptor in [SportID.walking.descriptor, SportID.running.descriptor] {
            #expect(descriptor.family == .onFoot)
            #expect(descriptor.location == .outdoor)
            #expect(descriptor.speedDisplay == .pace)
            #expect(descriptor.capabilities == [.route, .distance, .steps, .elevation])
        }
    }

    @Test("Read-side names are unchanged, and .other is no sport")
    func recordedActivityUnchanged() {
        #expect(RecordedActivity.hiking.label == kitText("Randonnée"))
        #expect(RecordedActivity.hiking.icon == ActivityGlyph.hike)
        #expect(RecordedActivity.other.label == kitText("Séance"))
        #expect(RecordedActivity.other.icon == ActivityGlyph.mixedCardio)
        #expect(RecordedActivity.other.sport == nil)
        for sport in SportID.allCases {
            #expect(RecordedActivity(sport: sport).sport == sport)
        }
        #expect(RecordedActivity(sport: nil) == .other)
    }

    @Test("The benchmark rules come from the table: a hike leads with its climb and keeps its pace to itself")
    func benchmarkRules() {
        #expect(SportID.walking.descriptor.benchmarks == .paced)
        #expect(SportID.running.descriptor.benchmarks == .paced)
        #expect(SportID.hiking.descriptor.benchmarks == .climbing)
        #expect(RecordedActivity.other.benchmarks == .paced)
    }

    @Test("A hike and a trail are one sport from start to finish, told by their climb")
    func hikeAndTrailKeepOneSport() {
        for sport in [SportID.hiking, .trailRunning] {
            #expect(sport.descriptor.followsGaitChanges == false)
            #expect(sport.descriptor.benchmarks == .climbing)
            #expect(sport.descriptor.liveLead == .climb)
        }
        for sport in [SportID.walking, .running] {
            #expect(sport.descriptor.followsGaitChanges)
            #expect(sport.descriptor.liveLead == .steps)
        }
        #expect(SportID.hiking.descriptor.gait == .walk)
        #expect(SportID.trailRunning.descriptor.gait == .run)
    }

    @Test("Every sport has its own word inside a sentence")
    func nounsAreDistinct() {
        let nouns = SportID.allCases.map(\.descriptor.noun)
        #expect(Set(nouns).count == SportID.allCases.count)
        #expect(RecordedActivity.running.verb == "tu cours")
    }

    @Test(
        "An indoor session has no route, no steps, no climb, and is priced by the minute",
        arguments: SportID.allCases.filter { $0.descriptor.family == .training }
    )
    func indoorSessions(sport: SportID) {
        let descriptor = sport.descriptor
        #expect(descriptor.location == .indoor)
        #expect(descriptor.tracksRoute == false)
        // Strength counts its sets (#876), and nothing else either.
        #expect(descriptor.capabilities.subtracting(.sets).isEmpty)
        #expect(descriptor.liveLead == .calories)
        #expect(descriptor.kcalPerStep == nil)
        #expect((descriptor.kcalPerMinute ?? 0) > 0)
        #expect(descriptor.benchmarks.comparesPace == false)
    }

    @Test("A treadmill run has steps, a distance and a pace, but no route and no climb")
    func treadmill() {
        let descriptor = SportID.indoorRunning.descriptor
        #expect(descriptor.family == .onFoot)
        #expect(descriptor.location == .indoor)
        #expect(descriptor.capabilities == [.distance, .steps])
        #expect(descriptor.tracksRoute == false)
        #expect(descriptor.measuresDistance)
        #expect(descriptor.showsElevation == false)
        #expect(descriptor.liveLead == .steps)
        #expect(descriptor.speedDisplay == .pace)
        #expect(descriptor.gait == .run)
        #expect(descriptor.followsGaitChanges == false)
        #expect(descriptor.kcalPerStep == SportID.running.descriptor.kcalPerStep)
        #expect(descriptor.benchmarks == .paced)
    }

    @Test("A phone session without steps is priced by its minutes")
    func indoorCalories() {
        let yoga = SessionRecord(startedAt: Date(timeIntervalSince1970: 1_800_000_000), elapsed: 30 * 60, activity: .yoga)
        #expect(yoga.estimatedCalories == 90)
        let hiit = SessionRecord(startedAt: Date(timeIntervalSince1970: 1_800_000_000), elapsed: 20 * 60, activity: .hiit)
        #expect(hiit.estimatedCalories == 160)
        let rowing = SessionRecord(startedAt: Date(timeIntervalSince1970: 1_800_000_000), elapsed: 30 * 60, activity: .rowing)
        #expect(rowing.estimatedCalories == 180)
    }

    @Test("A ride is a watch sport told by its distance and its speed in km/h (#749)", arguments: [SportID.cycling, .indoorCycling])
    func rides(sport: SportID) {
        let descriptor = sport.descriptor
        #expect(descriptor.family == .cycling)
        // An outdoor ride on both, an indoor one on the watch alone (#750).
        #expect(descriptor.devices == (sport == .cycling ? .phoneAndWatch : .watchOnly))
        #expect(descriptor.speedDisplay == .speed)
        #expect(descriptor.capabilities.contains(.cyclingSensors))
        #expect(descriptor.capabilities.contains(.steps) == false)
        #expect(descriptor.healthKitActivityRawValue == 13)
        #expect(descriptor.benchmarks.comparesPace == false)
        #expect(SportID.cycling.descriptor.location == .outdoor)
        #expect(SportID.indoorCycling.descriptor.location == .indoor)
    }

    @Test("A ride's speed reads in whole km/h, over a stretch or live")
    func speedText() {
        #expect(FouleeDomain.speedText(secondsPerKm: 150) == "24\u{00A0}km/h")
        #expect(TimeInterval(3_600).speedText(overKm: 25.4) == "25\u{00A0}km/h")
        #expect(TimeInterval(60).speedText(overKm: 0.01) == nil)
    }

    @Test("A phone ride's distance is summed along the route, jumps of the GPS left out (#750)")
    func routeDistance() {
        let start = Coordinate(latitude: 45.0, longitude: 5.0)
        // About 111 m north.
        let near = Coordinate(latitude: 45.001, longitude: 5.0)
        let far = Coordinate(latitude: 45.01, longitude: 5.0)
        #expect(abs(RouteDistance.meters(from: start, to: near) - 111.2) < 0.5)
        #expect(RouteDistance.step(from: nil, to: start) == 0)
        #expect(abs(RouteDistance.step(from: start, to: near) - 111.2) < 0.5)
        #expect(RouteDistance.step(from: near, to: far) == 0)
        #expect(SportID.cycling.descriptor.measuresDistanceAlongRoute)
        #expect(SportID.running.descriptor.measuresDistanceAlongRoute == false)
        #expect(SportID.cycling.descriptor.liveLead == .speed)
    }

    @Test("A pool counts its lengths from the distance, and a SWOLF adds seconds and strokes per length (#751)")
    func pool() {
        let pool = PoolLength(meters: 25)
        #expect(pool.laps(over: 500) == 20)
        #expect(pool.laps(over: 487) == 19)
        #expect(pool.laps(over: 0) == 0)
        #expect(PoolLength.presets.map(\.label) == ["25\u{00A0}m", "50\u{00A0}m", "33\u{00A0}m", "25\u{00A0}yd"])
        // 20 lengths in 10 minutes and 300 strokes: 30 s and 15 strokes each.
        #expect(swolf(duration: 600, strokes: 300, laps: 20) == 45)
        #expect(swolf(duration: 600, strokes: 300, laps: 0) == nil)
        #expect(SportID.poolSwimming.descriptor.devices == .watchOnly)
        #expect(SportID.poolSwimming.descriptor.healthKitActivityRawValue == 46)
    }

    @Test("The last pool chosen is remembered, an absurd one never read back (#751)")
    func poolPreference() {
        let store = StubStore()
        #expect(PoolLengthPreference.read(from: store) == .standard)
        PoolLengthPreference.write(PoolLength(meters: 50), to: store)
        #expect(PoolLengthPreference.read(from: store) == PoolLength(meters: 50))
        store.values[PoolLengthPreference.key] = 4_000.0
        #expect(PoolLengthPreference.read(from: store) == .standard)
    }

    private final class StubStore: SettingsKeyValueStore {
        var values: [String: Any] = [:]
        func object(forKey key: String) -> Any? { values[key] }
        func set(_ value: Any?, forKey key: String) { values[key] = value }
        func removeObject(forKey key: String) { values[key] = nil }
    }

    @Test("An open-water swim has a route and a pace per 100 m, and no pool to ask for (#752)")
    func openWater() {
        let descriptor = SportID.openWaterSwimming.descriptor
        #expect(descriptor.family == .swimming)
        #expect(descriptor.tracksRoute)
        #expect(descriptor.speedDisplay == .per100m)
        #expect(descriptor.countsPoolLengths == false)
        #expect(SportID.poolSwimming.descriptor.countsPoolLengths)
        // 20 minutes a kilometre is 2 minutes a 100 m.
        #expect(pacePer100mText(secondsPerKm: 1_250) == "2'05\"/100\u{00A0}m")
    }

    @Test("A gym or a pool session is a « séance », never a « sortie » (#1023)")
    func outingWord() {
        #expect(SportID.walking.descriptor.isOuting)
        #expect(SportID.cycling.descriptor.isOuting)
        #expect(!SportID.strength.descriptor.isOuting)
        #expect(!SportID.poolSwimming.descriptor.isOuting)
        #expect(!SportID.yoga.descriptor.isOuting)
    }
}
