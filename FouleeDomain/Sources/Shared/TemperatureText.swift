import Foundation

/// A temperature read in Celsius, written in the unit the person chose
/// (issue #1302): « 21 °C » in France, « 70°F » in the US or for whoever set
/// Fahrenheit in the system's settings.
///
/// The unit comes from `unitLocale`, the device's own locale: `Locale.app`
/// rebuilds the locale in the screen's language and drops the temperature
/// preference on the way. The words come from `locale`, as everywhere else.
nonisolated public enum TemperatureText {
    /// « 21° » — the figure alone, beside the sky's condition.
    public static func figure(celsius: Int, unitLocale: Locale = .current) -> String {
        "\(Int(measurement(celsius: celsius, unitLocale: unitLocale).value.rounded()))°"
    }

    /// « 21 °C », « 70°F ».
    public static func full(celsius: Int, unitLocale: Locale = .current, locale: Locale = .app) -> String {
        formatted(celsius: celsius, width: .abbreviated, unitLocale: unitLocale, locale: locale)
    }

    /// « 21 degrés Celsius », « 70 degrees Fahrenheit » — for VoiceOver.
    public static func spoken(celsius: Int, unitLocale: Locale = .current, locale: Locale = .app) -> String {
        formatted(celsius: celsius, width: .wide, unitLocale: unitLocale, locale: locale)
    }

    private static func measurement(celsius: Int, unitLocale: Locale) -> Measurement<UnitTemperature> {
        Measurement(value: Double(celsius), unit: UnitTemperature.celsius)
            .converted(to: UnitTemperature(forLocale: unitLocale, usage: .weather))
    }

    private static func formatted(
        celsius: Int,
        width: Measurement<UnitTemperature>.FormatStyle.UnitWidth,
        unitLocale: Locale,
        locale: Locale
    ) -> String {
        measurement(celsius: celsius, unitLocale: unitLocale).formatted(
            .measurement(width: width, usage: .asProvided, numberFormatStyle: .number.precision(.fractionLength(0)))
                .locale(locale)
        )
    }
}
