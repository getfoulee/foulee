import Testing
@testable import FouleeDomain

/// The symbol beside « 8° · Pluie » follows the sky (#1310).
@Suite("WeatherSky")
struct WeatherSkyTests {
    @Test("Under the rain, the symbol is a rain cloud, never a sun")
    func rain() {
        #expect(WeatherSky.rain.glyph == "cloud.rain.fill")
        #expect(!WeatherSky.rain.isSunny)
        #expect(WeatherSky.rain.isWet)
    }

    @Test("A clear sky keeps the sun and its warm colours")
    func clear() {
        #expect(WeatherSky.clear.glyph == "sun.max.fill")
        #expect(WeatherSky.clear.isSunny)
        #expect(!WeatherSky.clear.isWet)
    }

    @Test("The stored raw values never change", arguments: [
        (WeatherSky.clear, "clear"), (.partlyCloudy, "partlyCloudy"), (.cloudy, "cloudy"), (.rain, "rain"),
        (.snow, "snow"), (.storm, "storm"), (.wind, "wind"), (.fog, "fog"), (.hot, "hot"), (.frigid, "frigid"),
    ])
    func rawValues(_ sky: WeatherSky, _ raw: String) {
        #expect(sky.rawValue == raw)
    }
}
