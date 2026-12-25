import Foundation
import Testing
@testable import FouleeDomain

/// What the screens ask the unit system for: a tile's bare figure beside the
/// unit its label says, and a day's distance.
@Suite("Unit system on screen")
struct UnitSystemScreenTests {
    private let french = Locale(identifier: "fr_FR")
    private let american = Locale(identifier: "en_US")
    private let british = Locale(identifier: "en_GB")

    @Test("A tile's bare figure goes with the unit its label says")
    func bareFiguresOfATile() {
        #expect(paceFigure(secondsPerKm: 330, units: .metric) == "5'30\"")
        #expect(paceFigure(secondsPerKm: 330, units: .us) == "8'51\"")
        #expect(paceFigure(secondsPerKm: 327.5, roundedTo: 5, units: .metric) == "5'30\"")
        #expect(speedValue(secondsPerKm: 150, units: .metric) == 24)
        #expect(speedValue(secondsPerKm: 150, units: .us) == 15)
        #expect(elevationCount(meters: 120, units: .metric) == 120)
        #expect(elevationCount(meters: 120, units: .us) == 394)
        #expect(DistanceUnit.kilometres.speedSymbol == "km/h")
        #expect(DistanceUnit.miles.speedSymbol == "mph")
    }

    @Test("A day's distance reads in the region's unit, figure and words alike")
    func metricDistance() {
        #expect(MetricID.distance.formatted(4.2, locale: french) == "4,2")
        #expect(MetricID.distance.formatted(4.2, locale: american) == "2.6")
        #expect(MetricID.distance.formatted(4.2, locale: british) == "2.6")
        #expect(MetricID.distance.compactText(12.34, locale: american) == "7.7")
        #expect(plain(MetricID.distance.spokenText(4.2, locale: french)) == "4,2 kilomètres")
        #expect(plain(MetricID.distance.spokenText(4.2, locale: american)) == "2.6 miles")
        // A chart plots miles and labels them as they are.
        #expect(MetricID.distance.plotted(8.046_72, units: .us) == 5)
        #expect(MetricID.distance.plotted(5, units: .metric) == 5)
        #expect(MetricID.steps.plotted(5_000, units: .us) == 5_000)
        #expect(MetricID.distance.axisText(5) == "5,0")
        // The other metrics have one unit everywhere.
        #expect(MetricID.steps.formatted(5_391, locale: american) == "5,391")
        #expect(MetricID.calories.formatted(142.6, locale: american) == "143")
    }
}
