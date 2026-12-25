import Foundation
import Testing
@testable import FouleeDomain

/// A split is a kilometre, or a mile where the region counts in miles
/// (#1672): the same recorder, cut every 1 609.344 m.
@Suite("Mile splits")
struct MileSplitTests {
    private let french = Locale(identifier: "fr_FR")
    private let american = Locale(identifier: "en_US")
    private let british = Locale(identifier: "en_GB")

    /// Walk at `speed` m/s, one reading every 7 seconds.
    private func run(_ recorder: inout SplitRecorder, at speed: Double, for seconds: TimeInterval) {
        var now: TimeInterval = 0
        while now < seconds {
            now += 7
            recorder.record(distanceMeters: speed * now, elapsed: now)
        }
    }

    @Test("A split is 1 000 m in kilometres and 1 609.344 m in miles")
    func lengths() {
        #expect(DistanceUnit.kilometres.meters == 1_000)
        #expect(DistanceUnit.miles.meters == 1_609.344)
        #expect(UnitSystem.metric.distance.meters == 1_000)
        #expect(UnitSystem.us.distance.meters == 1_609.344)
        #expect(UnitSystem.uk.distance.meters == 1_609.344)
    }

    /// 2 m/s: a kilometre every 500 s, a mile every 804.672 s.
    @Test("The same walk is cut at the kilometre or at the mile", arguments: [
        (UnitSystem.metric, 500.0),
        (.us, 804.672),
        (.uk, 804.672)
    ])
    func boundary(units: UnitSystem, seconds: TimeInterval) throws {
        var recorder = SplitRecorder(units: units)
        run(&recorder, at: 2, for: 900)
        #expect(recorder.splits.count == 1)
        let split = try #require(recorder.splits.first)
        #expect(split.kilometre == 1)
        #expect(split.units == units)
        #expect(abs(split.duration - seconds) < 0.000_1)
    }

    @Test("A mile is crossed at 1 609.344 m, not a millimetre before")
    func exactBoundary() {
        var recorder = SplitRecorder(units: .us)
        recorder.record(distanceMeters: 0, elapsed: 0)
        recorder.record(distanceMeters: 1_609.343, elapsed: 800)
        #expect(recorder.splits.isEmpty)
        recorder.record(distanceMeters: 1_609.344, elapsed: 801)
        #expect(recorder.splits.map(\.kilometre) == [1])
        #expect(recorder.splits.first?.duration == 801)
        // The second mile at 3 218.688 m.
        recorder.record(distanceMeters: 3_218.687, elapsed: 1_600)
        #expect(recorder.splits.count == 1)
        recorder.record(distanceMeters: 3_218.688, elapsed: 1_601)
        #expect(recorder.splits.map(\.kilometre) == [1, 2])
    }

    @Test("A mile astride two sports shares out 1 609.344 m")
    func partsFillTheMile() throws {
        var recorder = SplitRecorder(units: .us)
        recorder.record(distanceMeters: 0, elapsed: 0, activity: .walking)
        recorder.record(distanceMeters: 1_000, elapsed: 700, activity: .walking)
        recorder.record(distanceMeters: 1_700, elapsed: 900, activity: .running)
        let split = try #require(recorder.splits.first)
        #expect(split.parts.map(\.activity) == [.walking, .running])
        #expect(abs(split.parts.map(\.meters).reduce(0, +) - 1_609.344) < 0.001)
        #expect(abs(split.parts.map(\.duration).reduce(0, +) - split.duration) < 0.001)
    }

    @Test("An outing picked up after the app died counts the miles behind it")
    func resumesInMiles() {
        var recorder = SplitRecorder(resuming: true, units: .us)
        // 4 km in: two whole miles are behind.
        recorder.record(distanceMeters: 4_000, elapsed: 2_000)
        recorder.record(distanceMeters: 5_000, elapsed: 2_500)
        #expect(recorder.splits.map(\.kilometre) == [3])
    }

    // MARK: - Read back from a route

    /// About 100 m a fix along a meridian.
    private func route(fixes: Int) -> [RouteSegment] {
        let start = Date(timeIntervalSince1970: 0)
        return [RouteSegment(
            id: UUID(),
            activity: RecordedActivity(sport: .walking),
            coordinates: (0..<fixes).map { Coordinate(latitude: 48 + Double($0) * 100.0 / 111_195, longitude: 2) },
            times: (0..<fixes).map { start.addingTimeInterval(Double($0) * 60) }
        )]
    }

    /// 2.7 km: two kilometres and 700 m, or one mile and 1 091 m.
    @Test("A stored route is cut again in the region's unit, its last stretch with it")
    func routeReadBack() throws {
        let metric = try #require(RouteKilometres.of(route(fixes: 28), units: .metric))
        #expect(metric.units == .metric)
        #expect(metric.splits.map(\.kilometre) == [1, 2])
        #expect(abs(try #require(metric.remainder).meters - 700) < 3)
        let miles = try #require(RouteKilometres.of(route(fixes: 28), units: .us))
        #expect(miles.units == .us)
        #expect(miles.splits.map(\.kilometre) == [1])
        #expect(miles.splits.allSatisfy { $0.units == .us })
        // A mile at 60 s a 100 m.
        #expect(abs(try #require(miles.splits.first).duration - 965.6) < 3)
        #expect(abs(try #require(miles.remainder).meters - 1_090.7) < 3)
        // 1.2 km is a kilometre and no mile.
        #expect(RouteKilometres.of(route(fixes: 13), units: .metric)?.splits.count == 1)
        #expect(RouteKilometres.of(route(fixes: 13), units: .us) == nil)
    }

    @Test("A map marks each mile, an arrow halfway between two")
    func marks() {
        // About 3.3 km due north: three kilometres, two miles.
        let start = Coordinate(latitude: 44.84, longitude: -0.58)
        let path = (0...300).map { Coordinate(latitude: start.latitude + Double($0) * 0.0001, longitude: start.longitude) }
        #expect(RouteMarks.kilometres(along: [path], units: .metric).count == 3)
        let miles = RouteMarks.kilometres(along: [path], units: .us)
        #expect(miles.count == 2)
        // One mile north is about 0.0145° of latitude.
        #expect(abs(miles[0].coordinate.latitude - (start.latitude + 0.014_5)) < 0.000_3)
        #expect(RouteMarks.arrows(along: [path], units: .us).count == 2)
        #expect(RouteMarks.shown(along: [path], units: .us).kilometres.map(\.number) == [1, 2])
    }

    // MARK: - Words

    @Test("The announcement names the kilometre or the mile")
    func announcements() {
        let kilometre = KilometreSplit(kilometre: 2, duration: 342)
        #expect(plain(kilometre.announcement(locale: french)) == "Kilomètre 2 en 5 minutes et 42 secondes")
        #expect(plain(kilometre.announcement(locale: american)) == "Kilometer 2 in 5 minutes, 42 seconds")
        let mile = KilometreSplit(kilometre: 2, duration: 551, units: .us)
        #expect(plain(mile.announcement(locale: american)) == "Mile 2 in 9 minutes, 11 seconds")
        #expect(plain(mile.announcement(locale: french)) == "Mile 2 en 9 minutes et 11 secondes")
        let british = KilometreSplit(kilometre: 2, duration: 551, units: .uk)
        #expect(british.announcement(locale: self.british) == "Mile 2 in \(spokenDurationText(seconds: 551, locale: self.british))")
    }

    /// 509 m in 150 s: 0.3 mile at 7'54" a mile.
    @Test("A mile that changed sport says the stretch under way in miles")
    func straddlingMile() {
        let parts = [
            KilometreSplit.Part(activity: .walking, meters: 1_100, duration: 700),
            KilometreSplit.Part(activity: .running, meters: 509.344, duration: 150)
        ]
        let mile = KilometreSplit(kilometre: 2, duration: 850, activities: [.walking, .running], parts: parts, units: .us)
        #expect(
            plain(mile.announcement(locale: american))
                == "Mile 2 in 14 minutes, 10 seconds, including 0.3 miles running at 7 minutes, 54 seconds per mile"
        )
        #expect(
            plain(mile.announcement(locale: french))
                == "Mile 2 en 14 minutes et 10 secondes, dont 0,3 mile de course à 7 minutes et 54 secondes par mile"
        )
    }

    /// A split built without a system, as every one was before miles: a
    /// kilometre, whatever the region reads it in.
    @Test("A kilometre split reads back as a kilometre")
    func kilometreUnchanged() {
        let split = KilometreSplit(kilometre: 3, duration: 300)
        #expect(split.units == .metric)
        #expect(split.title == "Kilomètre 3")
        #expect(plain(split.spokenText(locale: french)) == "Kilomètre 3 en 5 minutes")
        let part = KilometreSplit.Part(activity: .running, meters: 520, duration: 172.64)
        #expect(part.shareText(in: .metric) == "520 m · 5'32\"")
        #expect(part.shareText(in: .us) == "0,32 mi · 8'54\"")
        // Too short for a pace: the distance alone.
        #expect(KilometreSplit.Part(activity: .running, meters: 30, duration: 10).shareText(in: .metric) == "30 m")
    }

    @Test("The unit is named in a title and in a sentence, in both languages")
    func names() {
        #expect(DistanceUnit.kilometres.pluralName(locale: french) == "kilomètres")
        #expect(DistanceUnit.kilometres.pluralName(locale: american) == "kilometers")
        #expect(DistanceUnit.miles.pluralName(locale: french) == "miles")
        #expect(DistanceUnit.miles.pluralName(locale: american) == "miles")
        #expect(DistanceUnit.kilometres.singularName(locale: french) == "kilomètre")
        #expect(DistanceUnit.miles.singularName(locale: american) == "mile")
        #expect(DistanceUnit.kilometres.splitsTitle(locale: french) == "Kilomètres")
        #expect(DistanceUnit.miles.splitsTitle(locale: french) == "Miles")
        #expect(DistanceUnit.kilometres.splitTitle(3, locale: american) == "Kilometer 3")
        #expect(DistanceUnit.miles.splitTitle(3, locale: american) == "Mile 3")
        #expect(DistanceUnit.miles.splitTitle(3, locale: french) == "Mile 3")
    }
}
