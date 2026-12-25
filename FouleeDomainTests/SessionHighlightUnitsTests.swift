import Foundation
import Testing
@testable import FouleeDomain

/// The highlight in an American region (#1670): the same outings, compared
/// on the same metric figures, written in miles and feet. On the fixtures of
/// the suite.
extension SessionHighlightTests {
    // MARK: - Units

    @Test("A distance record reads in miles")
    func longestInMiles() {
        let records = records(sessions: 4, longestKm: 7.1)
        let highlight = SessionHighlight.pick(for: benchmark(outing(km: 8.4), records: records), units: .us)
        #expect(highlight.body == "5,2 mi aujourd'hui. La précédente faisait 4,4 mi.")
    }

    @Test("A climb record reads in feet")
    func highestClimbInFeet() {
        let records = records(sessions: 3, longestKm: 15, climbing: 3, highestClimb: 450, averageClimb: 300)
        let highlight = SessionHighlight.pick(for: benchmark(outing(.hiking, km: 12, elevation: 620), records: records), units: .us)
        #expect(highlight.body == "\(2_034.groupedText()) ft de dénivelé aujourd'hui. Le précédent record : \(1_476.groupedText()) ft.")
    }

    /// 342 s and 360 s a kilometre: 550 s and 579 s a mile.
    @Test("A pace record states its pace and its gain per mile")
    func fastestPerMile() {
        let highlight = SessionHighlight.pick(for: benchmark(outing(.running), pace: pace(342, average: 360, best: 345)), units: .us)
        #expect(highlight.angle == .record)
        #expect(highlight.body == "9'10\"/mi de moyenne, 29 s de mieux que d'habitude.")
    }

    @Test("A pace better than usual compares two paces per mile")
    func fasterThanUsualPerMile() {
        let highlight = SessionHighlight.pick(for: benchmark(outing(), pace: pace(605, average: 632, best: 590)), units: .us)
        #expect(highlight.body == "16'14\"/mi, contre 16'57\"/mi en moyenne ces 6 derniers mois.")
    }

    /// 625 s and 610 s a kilometre: 1 006 s and 982 s a mile.
    @Test("A trend counts its seconds per mile")
    func improvingPerMile() {
        let highlight = SessionHighlight.pick(
            for: benchmark(outing(), pace: pace(640, average: 632, best: 590, recent: 610, earlier: 625)),
            units: .us
        )
        #expect(highlight.body == "Depuis un mois, tu marches 24 s/mi plus vite qu'avant.")
    }

    @Test("A month ahead of the one before counts whole miles")
    func monthAheadInMiles() {
        let highlight = SessionHighlight.pick(for: benchmark(outing(), volume: volume(km: 32.3, lastMonth: 28.1)), units: .us)
        #expect(highlight.body == "20 mi depuis le 1er, contre 17 mi en septembre.")
    }

    @Test("The outing's own figures read in miles and feet")
    func arrivalInMiles() {
        #expect(SessionHighlight.pick(for: benchmark(outing(km: 5.2, minutes: 48, elevation: 120)), units: .us).body
            == "3,2 mi en 48 min, 394 ft de dénivelé. Le détail t'attend.")
    }

    @Test("In kilometres the line is what it always was")
    func metricIsExplicit() {
        #expect(SessionHighlight.pick(for: benchmark(outing(km: 5.2, minutes: 48, elevation: 120)), units: .metric).body
            == "5,2 km en 48 min, 120 m de dénivelé. Le détail t'attend.")
    }
}
