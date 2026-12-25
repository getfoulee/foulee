import Foundation
import Testing
@testable import FouleeDomain

/// The units follow the region; what is stored stays metric. Every case
/// names its system and its locale, so none depends on the machine.
@Suite("Unit system")
struct UnitSystemTests {
    private let french = Locale(identifier: "fr_FR")
    private let american = Locale(identifier: "en_US")
    private let british = Locale(identifier: "en_GB")

    @Test("The region gives the system: the US, the UK, metric everywhere else")
    func systemOfALocale() {
        #expect(UnitSystem(locale: french) == .metric)
        #expect(UnitSystem(locale: american) == .us)
        #expect(UnitSystem(locale: british) == .uk)
        #expect(UnitSystem(locale: Locale(identifier: "de_DE")) == .metric)
        #expect(UnitSystem(locale: Locale(identifier: "en_CA")) == .metric)
        // French screens on an American device: the region decides.
        #expect(UnitSystem(locale: american.speaking("fr")) == .us)
    }

    @Test("Each system counts in its own units")
    func table() {
        #expect(UnitSystem.allCases.map(\.distance.symbol) == ["km", "mi", "mi"])
        #expect(UnitSystem.allCases.map(\.climb.symbol) == ["m", "ft", "ft"])
        #expect(UnitSystem.allCases.map(\.load.symbol) == ["kg", "lb", "kg"])
        #expect(UnitSystem.allCases.map(\.volume) == [.litres, .fluidOunces, .litres])
    }

    @Test("A mile, a foot, a pound and a US fluid ounce are worth what they are defined as")
    func constants() {
        #expect(DistanceUnit.miles.kilometres == 1.609_344)
        #expect(ClimbUnit.feet.metres == 0.304_8)
        #expect(LoadUnit.pounds.kilograms == 0.453_592_37)
        #expect(VolumeUnit.millilitresPerFluidOunce == 29.573_529_562_5)
        #expect(DistanceUnit.kilometres.kilometres == 1)
        #expect(ClimbUnit.metres.metres == 1)
        #expect(LoadUnit.kilograms.kilograms == 1)
    }

    // MARK: - Distance

    @Test("A distance keeps its decimals in miles")
    func distance() {
        #expect(distanceText(km: 1.234, units: .metric, locale: french) == "1,23 km")
        #expect(distanceText(km: 1.234, units: .us, locale: american) == "0.77 mi")
        #expect(distanceText(km: 1.234, units: .uk, locale: british) == "0.77 mi")
        #expect(distanceText(km: 10, fractionDigits: 1, units: .us, locale: american) == "6.2 mi")
        #expect(distanceText(km: 10, fractionDigits: 1, units: .metric, locale: american) == "10.0 km")
        #expect(distanceValue(km: 5, units: .us, locale: american) == "3.11")
        #expect(distanceValue(km: 5, units: .metric, locale: french) == "5,00")
    }

    @Test("A distance rounds at the mile as it does at the kilometre")
    func distanceEdges() {
        let mile = DistanceUnit.miles.kilometres
        #expect(distanceText(km: 0.99 * mile, units: .us, locale: american) == "0.99 mi")
        #expect(distanceText(km: 0.99 * mile, fractionDigits: 1, units: .us, locale: american) == "1.0 mi")
        #expect(distanceText(km: 0.994 * mile, units: .us, locale: american) == "0.99 mi")
        #expect(distanceText(km: 0.996 * mile, units: .us, locale: american) == "1.00 mi")
        #expect(distanceText(km: mile, units: .us, locale: american) == "1.00 mi")
        #expect(distanceText(km: mile, fractionDigits: 0, units: .us, locale: american) == "1 mi")
        #expect(distanceText(km: 0, units: .us, locale: american) == "0.00 mi")
        #expect(distanceText(km: 0, units: .metric, locale: french) == "0,00 km")
        #expect(distanceText(km: 12_345.678, units: .us, locale: american) == "7,671.25 mi")
        #expect(distanceText(km: 12_345.678, units: .metric, locale: american) == "12,345.68 km")
    }

    @Test("VoiceOver hears a distance in the system's words")
    func spokenDistance() {
        #expect(plain(spokenDistanceText(km: 4.2, units: .metric, locale: french)) == "4,2 kilomètres")
        #expect(plain(spokenDistanceText(km: 4.2, units: .metric, locale: american)) == "4.2 kilometers")
        #expect(plain(spokenDistanceText(km: 4.2, units: .us, locale: american)) == "2.6 miles")
        #expect(plain(spokenDistanceText(km: 4.2, units: .uk, locale: american)) == "2.6 miles")
        #expect(plain(spokenDistanceText(km: DistanceUnit.miles.kilometres, units: .us, locale: american)) == "1 mile")
    }

    // MARK: - Pace and speed

    @Test("A pace has the same shape per mile as per kilometre")
    func pace() {
        #expect(paceText(secondsPerKm: 330, roundedTo: 1, units: .metric) == "5'30\"/km")
        #expect(paceText(secondsPerKm: 330, roundedTo: 1, units: .us) == "8'51\"/mi")
        #expect(paceText(secondsPerKm: 330, roundedTo: 1, units: .uk) == "8'51\"/mi")
        // Converted, then rounded once to the step.
        #expect(paceText(secondsPerKm: 330, roundedTo: 5, units: .us) == "8'50\"/mi")
        #expect(TimeInterval(1_800).paceText(overKm: 5, units: .us) == "9'39\"/mi")
        #expect(TimeInterval(1_800).paceText(overKm: 5, units: .metric) == "6'00\"/km")
        // Too short a stretch says nothing, in any system.
        #expect(TimeInterval(20).paceText(overKm: 0.04, units: .us) == nil)
    }

    @Test("A pace per mile rounds to the second, a half going up", arguments: [
        // 59.38 s and 59.55 s a mile.
        (36.9, "0'59\"/mi"),
        (37.0, "1'00\"/mi"),
        (0.0, "0'00\"/mi"),
        (TimeInterval.infinity, "0'00\"/mi"),
        // 99 minutes a kilometre: 9 559.5 s a mile.
        (5_940.0, "159'20\"/mi")
    ])
    func paceEdges(secondsPerKm: TimeInterval, written: String) {
        #expect(paceText(secondsPerKm: secondsPerKm, roundedTo: 1, units: .us) == written)
    }

    @Test("VoiceOver says the pace that is written")
    func spokenPace() {
        #expect(plain(spokenPaceText(secondsPerKm: 330, units: .metric, locale: french)) == "5 minutes et 30 secondes par kilomètre")
        #expect(plain(spokenPaceText(secondsPerKm: 330, units: .us, locale: french)) == "8 minutes et 51 secondes par mile")
        #expect(plain(spokenPaceText(secondsPerKm: 330, units: .us, locale: american)) == "8 minutes, 51 seconds per mile")
        #expect(plain(spokenPaceText(secondsPerKm: 330, units: .uk, locale: american)) == "8 minutes, 51 seconds per mile")
        #expect(plain(spokenPaceText(secondsPerKm: 330, units: .metric, locale: american)) == "5 minutes, 30 seconds per kilometer")
        // Without a system, the locale's.
        #expect(plain(spokenPaceText(secondsPerKm: 330, locale: french)) == "5 minutes et 30 secondes par kilomètre")
        #expect(plain(TimeInterval(1_800).spokenPaceText(overKm: 5, units: .us)) == "9 minutes et 39 secondes par mile")
    }

    @Test("A speed reads in km/h or in mph, to the whole unit")
    func speed() {
        #expect(speedText(secondsPerKm: 150, units: .metric) == "24\u{00A0}km/h")
        #expect(speedText(secondsPerKm: 150, units: .us) == "15\u{00A0}mph")
        #expect(speedText(secondsPerKm: 150, units: .uk) == "15\u{00A0}mph")
        #expect(TimeInterval(1_500).speedText(overKm: 10, units: .us) == "15\u{00A0}mph")
        #expect(TimeInterval(20).speedText(overKm: 0.04, units: .us) == nil)
        #expect(spokenSpeedText(secondsPerKm: 150, units: .metric) == "24 kilomètres par heure")
        #expect(spokenSpeedText(secondsPerKm: 150, units: .us) == "15 miles par heure")
        // A mile an hour, in the singular.
        #expect(spokenSpeedText(secondsPerKm: 3_600 / DistanceUnit.miles.kilometres, units: .us) == "1 mile par heure")
    }

    @Test("A swim's pace stays per 100 m: it follows the pool, not the region")
    func poolPace() {
        #expect(pacePer100mText(secondsPerKm: 1_255) == "2'06\"/100\u{00A0}m")
        #expect(plain(spokenPacePer100mText(secondsPerKm: 1_255, locale: american)) == "2 minutes, 6 seconds per 100 meters")
    }

    // MARK: - Climb

    @Test("A climb reads in whole metres or whole feet")
    func elevation() {
        #expect(elevationText(meters: 120, units: .metric, locale: french) == "120 m")
        #expect(elevationText(meters: 1_249.6, units: .metric, locale: french) == "\(1_250.groupedText(locale: french)) m")
        #expect(elevationText(meters: 120, units: .us, locale: american) == "394 ft")
        #expect(elevationText(meters: 1_249.6, units: .us, locale: american) == "4,100 ft")
        #expect(elevationText(meters: 1_249.6, units: .uk, locale: british) == "4,100 ft")
        #expect(elevationText(meters: 0, units: .metric, locale: french) == "0 m")
        #expect(elevationText(meters: 0, units: .us, locale: american) == "0 ft")
        #expect(elevationText(meters: ClimbUnit.feet.metres, units: .us, locale: american) == "1 ft")
        #expect(elevationText(meters: 8_848.86, units: .us, locale: american) == "29,032 ft")
        #expect(elevationText(meters: .nan, units: .us, locale: american) == "0 ft")
    }

    @Test("VoiceOver hears a climb and a descent in words")
    func spokenElevation() {
        #expect(spokenElevationText(meters: 120, .up, units: .metric, locale: french) == "120 mètres de montée")
        #expect(spokenElevationText(meters: 115, .down, units: .metric, locale: french) == "115 mètres de descente")
        #expect(spokenElevationText(meters: 120, .up, units: .metric, locale: american) == "120 meters up")
        #expect(spokenElevationText(meters: 120, .up, units: .us, locale: american) == "394 feet up")
        #expect(spokenElevationText(meters: 115, .down, units: .uk, locale: american) == "377 feet down")
        #expect(spokenElevationText(meters: 120, .up, units: .us, locale: french) == "394 pieds de montée")
        #expect(spokenElevationText(meters: 115, .down, units: .us, locale: french) == "377 pieds de descente")
        #expect(spokenElevationText(meters: ClimbUnit.feet.metres, .up, units: .us, locale: american) == "1 foot up")
        #expect(spokenElevationText(meters: ClimbUnit.feet.metres, .down, units: .us, locale: american) == "1 foot down")
    }

    // MARK: - Load

    @Test("A load reads in kilograms, or in pounds to the nearest half")
    func load() {
        #expect(loadText(kilograms: 40, units: .metric, locale: french) == "40\u{00A0}kg")
        #expect(loadText(kilograms: 22.5, units: .metric, locale: french) == "22,5\u{00A0}kg")
        #expect(loadText(kilograms: 22.5, units: .uk, locale: british) == "22.5\u{00A0}kg")
        // 49.60 lb, 44.09 lb, 220.46 lb.
        #expect(loadText(kilograms: 22.5, units: .us, locale: american) == "49.5\u{00A0}lb")
        #expect(loadText(kilograms: 20, units: .us, locale: american) == "44\u{00A0}lb")
        #expect(loadText(kilograms: 100, units: .us, locale: american) == "220.5\u{00A0}lb")
        #expect(loadText(kilograms: 0, units: .us, locale: american) == "0\u{00A0}lb")
        #expect(loadText(kilograms: 500, units: .us, locale: american) == "1,102.5\u{00A0}lb")
        // Without a system, the locale's.
        #expect(loadText(kilograms: 20, locale: american) == "44\u{00A0}lb")
        #expect(loadText(kilograms: 20, locale: british) == "20\u{00A0}kg")
        #expect(setText(reps: 10, loadKilograms: 40, locale: american) == "10\u{00A0}×\u{00A0}88\u{00A0}lb")
    }

    @Test("VoiceOver says the load that is written")
    func spokenLoad() {
        #expect(plain(spokenLoadText(kilograms: 22.5, units: .metric, locale: french))?.hasPrefix("22,5 kilogramme") == true)
        #expect(plain(spokenLoadText(kilograms: 22.5, units: .metric, locale: american)) == "22.5 kilograms")
        #expect(plain(spokenLoadText(kilograms: 22.5, units: .us, locale: american)) == "49.5 pounds")
        #expect(plain(spokenLoadText(kilograms: 22.5, units: .uk, locale: american)) == "22.5 kilograms")
        #expect(plain(spokenLoadText(kilograms: 20, locale: american)) == "44 pounds")
    }

    // MARK: - Water

    @Test("Water reads in litres and millilitres, or in whole US fluid ounces")
    func volume() {
        #expect(volumeText(millilitres: 1_500, units: .metric, locale: french) == "1,5 L")
        #expect(volumeText(millilitres: 1_500, units: .uk, locale: british) == "1.5 L")
        // 50.72 fl oz.
        #expect(volumeText(millilitres: 1_500, units: .us, locale: american) == "51 fl oz")
        #expect(volumeText(millilitres: 0, units: .us, locale: american) == "0 fl oz")
        #expect(volumeText(millilitres: 0, units: .metric, locale: french) == "0,0 L")
        #expect(volumeText(millilitres: 100_000, units: .us, locale: american) == "3,381 fl oz")
        #expect(servingText(millilitres: 250, units: .metric, locale: french) == "250 ml")
        #expect(servingText(millilitres: 250, units: .uk, locale: british) == "250 ml")
        // 8.45 fl oz.
        #expect(servingText(millilitres: 250, units: .us, locale: american) == "8 fl oz")
        #expect(VolumeUnit.fluidOunces(millilitres: 15) == 1)
        #expect(VolumeUnit.fluidOunces(millilitres: 14) == 0)
    }

    @Test("VoiceOver hears water in the system's words")
    func spokenVolume() {
        #expect(plain(spokenVolumeText(millilitres: 1_500, units: .metric, locale: french)) == "1,5 litre")
        #expect(plain(spokenVolumeText(millilitres: 2_000, units: .metric, locale: american)) == "2.0 liters")
        #expect(spokenVolumeText(millilitres: 1_500, units: .us, locale: american) == "51 fluid ounces")
        #expect(spokenVolumeText(millilitres: 1_500, units: .us, locale: french) == "51 onces liquides")
        #expect(spokenVolumeText(millilitres: 30, units: .us, locale: american) == "1 fluid ounce")
        #expect(spokenServingText(millilitres: 250, units: .metric, locale: french) == "250 millilitres")
        #expect(spokenServingText(millilitres: 250, units: .us, locale: american) == "8 fluid ounces")
    }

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
        // The other metrics have one unit everywhere.
        #expect(MetricID.steps.formatted(5_391, locale: american) == "5,391")
        #expect(MetricID.calories.formatted(142.6, locale: american) == "143")
    }

    /// iOS lets a person in France count in miles, and one in the US in
    /// kilometres (Réglages, « Système de mesure »): the locale carries it,
    /// and the app's locale keeps it when it changes the language.
    @Test("The measurement system chosen in the device's settings wins over the region")
    func chosenSystem() {
        let metricAmerican = Locale(identifier: "en_US@measure=metric")
        let imperialFrench = Locale(identifier: "fr_FR@measure=ussystem")
        let britishFrench = Locale(identifier: "fr_FR@measure=uksystem")
        #expect(UnitSystem(locale: metricAmerican) == .metric)
        #expect(UnitSystem(locale: imperialFrench) == .us)
        #expect(UnitSystem(locale: britishFrench) == .uk)
        let app = Locale.app(device: metricAmerican, preferences: ["fr"], screenLanguages: ["fr", "en"])
        #expect(app.language.languageCode == .french)
        #expect(UnitSystem(locale: app) == .metric)
        let english = Locale.app(device: imperialFrench, preferences: ["en"], screenLanguages: ["fr", "en"])
        #expect(english.language.languageCode == .english)
        #expect(UnitSystem(locale: english) == .us)
        #expect(1.234.kmText(locale: metricAmerican) == "1.23 km")
        #expect(1.234.kmText(locale: imperialFrench) == "0,77 mi")
    }

    // MARK: - What was written before the unit system

    /// The helpers the screens already call, read in the scheme's fr_FR.
    @Test("The metric text of every helper is what it was")
    func legacyMetric() {
        #expect(0.0.kmText() == "0,00 km")
        #expect(1.234.kmText() == "1,23 km")
        #expect(42.2.kmText() == "42,20 km")
        #expect(3.0.kmText(fractionDigits: 1) == "3,0 km")
        #expect(1.234.kmText(locale: french) == "1,23 km")
        #expect(1.234.kmValue() == "1,23")
        #expect(paceText(secondsPerKm: 330, roundedTo: 1) == "5'30\"/km")
        #expect(paceText(secondsPerKm: 327.5, roundedTo: 5) == "5'30\"/km")
        #expect(TimeInterval(1_800).paceText(overKm: 5) == "6'00\"/km")
        #expect(plain(TimeInterval(1_800).spokenPaceText(overKm: 5)) == "6 minutes par kilomètre")
        #expect(speedText(secondsPerKm: 150) == "24\u{00A0}km/h")
        #expect(spokenSpeedText(secondsPerKm: 150) == "24 kilomètres par heure")
        #expect(TimeInterval(1_500).speedText(overKm: 10) == "24\u{00A0}km/h")
        #expect(loadText(kilograms: 40) == "40\u{00A0}kg")
        #expect(loadText(kilograms: 22.5) == "22,5\u{00A0}kg")
        #expect(setText(reps: 10, loadKilograms: 40) == "10\u{00A0}×\u{00A0}40\u{00A0}kg")
        #expect(litres(1_500) == "1,5")
        #expect(litres(0) == "0,0")
        #expect(MetricID.distance.unit == "km")
        #expect(MetricID.distance.formattedWithUnit(4.2) == "4,2 km")
        #expect(Elevation(ascent: 120, descent: 115).text == "↑ 120 m · ↓ 115 m")
        #expect(Elevation(ascent: 120, descent: 115).spokenText == "120 mètres de montée, 115 mètres de descente")
    }

    /// A bare figure has its unit written by its caller: it stays metric in
    /// every region, with the words said for it.
    @Test("A figure without its unit stays in kilometres and litres")
    func bareFigures() {
        #expect(1.234.kmValue(locale: american) == "1.23")
        #expect(litres(1_500, locale: american) == "1.5")
        #expect(spokenLitresText(2_000, locale: american) == "2.0 liters")
        #expect(spokenMillilitresText(250, locale: american) == "250 milliliters")
    }
}
