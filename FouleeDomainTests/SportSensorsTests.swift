import Testing
@testable import FouleeDomain

/// CoreMotion and the barometer open only for the sports that read them (#1043).
@Suite("Sport sensors")
struct SportSensorsTests {
    @Test("A walk or a run reads the motion and the altitude")
    func onFoot() {
        for sport in [SportID.walking, .running] {
            #expect(sport.descriptor.readsMotion)
            #expect(sport.descriptor.readsAltitude)
        }
    }

    @Test("Indoor sessions without steps open neither", arguments: [
        SportID.strength, .yoga, .rowing, .indoorCycling, .poolSwimming,
    ])
    func indoors(sport: SportID) {
        #expect(sport.descriptor.readsMotion == false)
        #expect(sport.descriptor.readsAltitude == false)
    }

    @Test("A day on the slopes reads the barometer for its runs, not the pedometer")
    func slopes() {
        #expect(SportID.downhillSkiing.descriptor.readsAltitude)
        #expect(SportID.downhillSkiing.descriptor.readsMotion == false)
    }
}
