import Foundation

// One formatter per quantity, written and spoken, from the metric value that
// is stored to the text of a `UnitSystem`. The pace, the speed and the load
// have theirs beside their rounding: `paceText(secondsPerKm:roundedTo:units:)`,
// `speedText(secondsPerKm:units:)`, `loadText(kilograms:units:locale:)`.
//
// The pace of a swim stays per 100 m in every system
// (`pacePer100mText(secondsPerKm:roundedTo:)`): it follows the pool, which is
// measured in metres, not the region.

// MARK: - Distance

/// A distance stored in kilometres as a bare figure of `units`, `1,23` or
/// `0.77`: the caller writes the unit, `units.distance.symbol`, beside it.
nonisolated public func distanceValue(
    km: Double,
    fractionDigits: Int = 2,
    units: UnitSystem = .current,
    locale: Locale = .app
) -> String {
    (km / units.distance.kilometres).decimalText(fractionDigits: fractionDigits, locale: locale)
}

/// « 1,23 km », « 0.77 mi »: the same decimals in miles as in kilometres.
nonisolated public func distanceText(
    km: Double,
    fractionDigits: Int = 2,
    units: UnitSystem = .current,
    locale: Locale = .app
) -> String {
    "\(distanceValue(km: km, fractionDigits: fractionDigits, units: units, locale: locale)) \(units.distance.symbol)"
}

/// « 4,2 kilomètres », « 2.6 miles », as VoiceOver says it: the written unit
/// is spelled out letter by letter (issue #600).
nonisolated public func spokenDistanceText(km: Double, units: UnitSystem = .current, locale: Locale = .app) -> String {
    Measurement(value: km / units.distance.kilometres, unit: units.distance.dimension).formatted(
        .measurement(width: .wide, usage: .asProvided, numberFormatStyle: .number.precision(.fractionLength(0...1)))
            .locale(locale)
    )
}

// MARK: - Climb and descent

/// Which way a height was covered, for the words VoiceOver says.
nonisolated public enum ElevationDirection: Sendable {
    case up
    case down
}

/// « 1 250 m », « 4 101 ft »: a climb or a descent stored in metres, to the
/// whole unit.
nonisolated public func elevationText(meters: Double, units: UnitSystem = .current, locale: Locale = .app) -> String {
    "\(elevationCount(meters: meters, units: units).groupedText(locale: locale)) \(units.climb.symbol)"
}

/// « 120 mètres de montée », « 394 feet up », as VoiceOver says it.
nonisolated public func spokenElevationText(
    meters: Double,
    _ direction: ElevationDirection,
    units: UnitSystem = .current,
    locale: Locale = .app
) -> String {
    let count = elevationCount(meters: meters, units: units)
    return switch (units.climb, direction) {
    case (.metres, .up): kitText("\(count) mètres de montée", locale: locale)
    case (.metres, .down): kitText("\(count) mètres de descente", locale: locale)
    case (.feet, .up): kitText("\(count) pieds de montée", locale: locale)
    case (.feet, .down): kitText("\(count) pieds de descente", locale: locale)
    }
}

/// A climb or a descent in whole metres or feet, the bare figure of a tile
/// whose label says `units.climb.symbol`. Finite first: `Int(_:)` on an
/// infinity or a NaN is a crash, not a rounding.
nonisolated public func elevationCount(meters: Double, units: UnitSystem = .current) -> Int {
    let count = (meters / units.climb.metres).rounded()
    return count.isFinite ? Int(count) : 0
}

// MARK: - Water

/// « 1,5 », « 51 »: a day's water stored in millilitres as a bare figure,
/// litres to one decimal or whole US fluid ounces. The caller writes the
/// unit, `units.volume.symbol`, beside it.
nonisolated public func volumeValue(millilitres: Int, units: UnitSystem = .current, locale: Locale = .app) -> String {
    switch units.volume {
    case .litres: litres(millilitres, locale: locale)
    case .fluidOunces: VolumeUnit.fluidOunces(millilitres: millilitres).groupedText(locale: locale)
    }
}

/// « 1,5 L », « 51 fl oz »: a day's water with its unit.
nonisolated public func volumeText(millilitres: Int, units: UnitSystem = .current, locale: Locale = .app) -> String {
    "\(volumeValue(millilitres: millilitres, units: units, locale: locale)) \(units.volume.symbol)"
}

/// « 0,9 / 2,0 L », « 30 / 68 fl oz »: the water drunk against the day's
/// goal, the unit said once.
nonisolated public func hydrationText(intakeML: Int, goalML: Int, units: UnitSystem = .current, locale: Locale = .app) -> String {
    let intake = volumeValue(millilitres: intakeML, units: units, locale: locale)
    return "\(intake) / \(volumeText(millilitres: goalML, units: units, locale: locale))"
}

/// « 250 ml », « 8 fl oz »: a glass, in millilitres as it is stored or in
/// whole US fluid ounces.
nonisolated public func servingText(millilitres: Int, units: UnitSystem = .current, locale: Locale = .app) -> String {
    switch units.volume {
    case .litres: "\(millilitres) ml"
    case .fluidOunces: fluidOuncesText(millilitres: millilitres, locale: locale)
    }
}

/// « 1,5 litre », « 2,0 litres » (#1474), « 51 fluid ounces »: a day's
/// water as VoiceOver says it. Foundation's own units agree with the number,
/// which a catalog key with a decimal argument cannot do, and the rounding is
/// the one of `litres(_:)`, so the words match the figure drawn.
nonisolated func spokenVolumeText(millilitres: Int, units: UnitSystem = .current, locale: Locale = .app) -> String {
    switch units.volume {
    case .litres:
        Measurement(value: Double(millilitres) / 1_000, unit: UnitVolume.liters).formatted(
            .measurement(width: .wide, usage: .asProvided, numberFormatStyle: .number.precision(.fractionLength(1)))
                .locale(locale)
        )
    case .fluidOunces:
        spokenFluidOuncesText(millilitres: millilitres, locale: locale)
    }
}

/// « 250 millilitres », « 8 fluid ounces »: a glass as VoiceOver says it.
nonisolated func spokenServingText(millilitres: Int, units: UnitSystem = .current, locale: Locale = .app) -> String {
    switch units.volume {
    case .litres:
        Measurement(value: Double(millilitres), unit: UnitVolume.milliliters)
            .formatted(.measurement(width: .wide, usage: .asProvided).locale(locale))
    case .fluidOunces:
        spokenFluidOuncesText(millilitres: millilitres, locale: locale)
    }
}

nonisolated private func fluidOuncesText(millilitres: Int, locale: Locale) -> String {
    "\(VolumeUnit.fluidOunces(millilitres: millilitres).groupedText(locale: locale)) fl oz"
}

/// In the catalog's words rather than Foundation's, which says « US fluid
/// ounces » to an American.
nonisolated private func spokenFluidOuncesText(millilitres: Int, locale: Locale) -> String {
    kitText("\(VolumeUnit.fluidOunces(millilitres: millilitres)) onces liquides", locale: locale)
}
