import FouleeDomain
import Foundation
import WeatherKit

/// Labels + walk-friendly advice, in the screens' language (issue #587), for
/// the handful of `WeatherCondition` cases the user will realistically see at
/// midday in metropolitan France.
/// Falls back to a long-dash for exotic ones (volcanic ash, …). The sky
/// picks the symbol drawn beside the label (#1310).
nonisolated enum WeatherSummary {
    /// « Pluie », « prends ton parapluie » and the sky its symbol is drawn from.
    struct Reading {
        let label: String
        let advice: String
        let sky: WeatherSky?

        init(_ label: String, _ advice: String, _ sky: WeatherSky?) {
            self.label = label
            self.advice = advice
            self.sky = sky
        }
    }

    static func describe(
        condition: WeatherCondition,
        temperatureCelsius: Double
    ) -> Reading {
        switch condition {
        case .clear, .mostlyClear:
            return Reading(String(localized: "Ensoleillé"), temperatureAdvice(temperatureCelsius), .clear)
        case .partlyCloudy, .mostlyCloudy:
            return Reading(String(localized: "Partiellement nuageux"), temperatureAdvice(temperatureCelsius), .partlyCloudy)
        case .cloudy:
            return Reading(String(localized: "Nuageux"), temperatureAdvice(temperatureCelsius), .cloudy)
        case .rain, .heavyRain, .drizzle, .freezingRain, .sunShowers:
            return Reading(String(localized: "Pluie"), String(localized: "prends ton parapluie"), .rain)
        case .snow, .heavySnow, .blowingSnow, .flurries, .wintryMix, .sunFlurries:
            return Reading(String(localized: "Neige"), String(localized: "couvre-toi"), .snow)
        case .thunderstorms, .strongStorms, .isolatedThunderstorms, .scatteredThunderstorms:
            return Reading(String(localized: "Orage"), String(localized: "reste à l'abri"), .storm)
        case .windy, .breezy, .blowingDust:
            return Reading(String(localized: "Venteux"), String(localized: "habille-toi en couches"), .wind)
        case .foggy, .haze, .smoky:
            return Reading(String(localized: "Brouillard"), String(localized: "visibilité réduite"), .fog)
        case .hot:
            return Reading(String(localized: "Chaud"), String(localized: "chapeau + eau"), .hot)
        case .frigid:
            return Reading(String(localized: "Glacial"), String(localized: "couvre-toi"), .frigid)
        default:
            return Reading("—", "", nil)
        }
    }

    private static func temperatureAdvice(_ celsius: Double) -> String {
        switch celsius {
        case ..<5: String(localized: "couvre-toi")
        case 5..<15: String(localized: "veste légère")
        case 15..<25: String(localized: "idéal")
        case 25..<30: String(localized: "T-shirt")
        default: String(localized: "chapeau + eau")
        }
    }
}
