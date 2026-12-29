import Testing
@testable import FouleeDomain

/// The pairs below are the contract with
/// `source/SportCatalog.mc` in getfoulee/garmin, pinned there by
/// `sessionMessageNamesEachSportWithGarminsNumbers`.
@Suite("Garmin sports")
struct GarminSportTests {
    @Test("Every sport the Garmin app records reads back as itself", arguments: SportID.allCases)
    func garminRoundTrip(sport: SportID) {
        guard let garmin = sport.descriptor.garmin else { return }
        #expect(SportID(garmin: garmin) == sport)
        #expect(SessionActivity(sport: sport) != nil)
    }

    @Test("The Garmin app records the first sports and pool swims, not rides yet")
    func garminSports() {
        let recorded = SportID.allCases.filter { $0.descriptor.garmin != nil }
        #expect(recorded == [
            .walking, .running, .hiking, .trailRunning, .strength, .hiit, .yoga, .rowing, .elliptical, .indoorRunning,
            .poolSwimming,
        ])
        #expect(Set(recorded.compactMap(\.descriptor.garmin)).count == recorded.count)
    }

    @Test("Garmin's numbers name the sport, a sub-sport Foulée doesn't record reads as its plain sport")
    func garminNumbers() {
        #expect(SportID(garmin: GarminSport(sport: 11)) == .walking)
        #expect(SportID(garmin: GarminSport(sport: 1, subSport: 3)) == .trailRunning)
        #expect(SportID(garmin: GarminSport(sport: 1, subSport: 1)) == .indoorRunning)
        #expect(SportID(garmin: GarminSport(sport: 10, subSport: 20)) == .strength)
        #expect(SportID(garmin: GarminSport(sport: 5, subSport: 17)) == .poolSwimming)
        // A run on a track: still a run.
        #expect(SportID(garmin: GarminSport(sport: 1, subSport: 4)) == .running)
        // Cardio training, or a ride: nothing Foulée's Garmin app records.
        #expect(SportID(garmin: GarminSport(sport: 10, subSport: 26)) == nil)
        #expect(SportID(garmin: GarminSport(sport: 2)) == nil)
    }
}
