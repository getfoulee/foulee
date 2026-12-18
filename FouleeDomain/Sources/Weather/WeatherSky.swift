import Foundation

/// The sky a forecast describes, grouped like its label (« Pluie »,
/// « Neige », …), so the symbol beside « 8° · Pluie » is a rain cloud and
/// never a sun (#1310).
///
/// Pure model, so the app and the widgets draw the same symbol. The raw values
/// are stored in the app group (`WidgetSnapshot.weatherSky`), so they never
/// change.
nonisolated public enum WeatherSky: String, Codable, Sendable {
    case clear
    case partlyCloudy
    case cloudy
    case rain
    case snow
    case storm
    case wind
    case fog
    case hot
    case frigid

    /// The SF Symbol drawn beside the forecast, on every screen.
    public var glyph: String {
        switch self {
        case .clear: "sun.max.fill"
        case .partlyCloudy: "cloud.sun.fill"
        case .cloudy: "cloud.fill"
        case .rain: "cloud.rain.fill"
        case .snow: "cloud.snow.fill"
        case .storm: "cloud.bolt.rain.fill"
        case .wind: "wind"
        case .fog: "cloud.fog.fill"
        case .hot: "thermometer.sun.fill"
        case .frigid: "thermometer.snowflake"
        }
    }

    /// The sun shows: the symbol takes the warm colours.
    public var isSunny: Bool {
        switch self {
        case .clear, .partlyCloudy, .hot: true
        default: false
        }
    }

    /// Something falls from the sky: rain, snow or a storm.
    public var isWet: Bool {
        switch self {
        case .rain, .snow, .storm: true
        default: false
        }
    }
}
