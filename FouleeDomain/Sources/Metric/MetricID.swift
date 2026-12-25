import Foundation

/// A day metric, and the one place each of its facts lives (issue #721):
/// where its total comes from, its symbol, its unit, how it is written in full,
/// in short and aloud.
///
/// Pure model (no HealthKit, no SwiftUI), so every target reads the same
/// table: the app, the watch, the widgets, the complications and the Live
/// Activity. HealthKit types are resolved from `healthKitSource` by the one
/// extension in `HealthKitTodaySums`, colours by `MetricID+Style`.
///
/// The raw values are stored — the watch complication caches its last read
/// under them — so they never change.
nonisolated public enum MetricID: String, CaseIterable, Identifiable, Sendable {
    case steps
    case minutes
    case distance
    case calories

    public var id: String { rawValue }

    /// The HealthKit quantity a day's total is summed from, kept as raw
    /// strings because the kit stays free of HealthKit (ADR 0007).
    public struct HealthKitSource: Equatable, Sendable {
        /// `HKQuantityTypeIdentifier.rawValue`.
        public let quantityIdentifier: String
        /// An `HKUnit` unit string, already the display unit: the sum needs no
        /// scaling, so no reader can forget one (issue #774 showed metres as km).
        public let unit: String
    }

    /// The HealthKit quantity this metric's daily total is read from. Minutes
    /// also count workouts on top (`ActiveMinutes.merged`).
    public var healthKitSource: HealthKitSource {
        switch self {
        case .steps: HealthKitSource(quantityIdentifier: "HKQuantityTypeIdentifierStepCount", unit: "count")
        case .minutes: HealthKitSource(quantityIdentifier: "HKQuantityTypeIdentifierAppleExerciseTime", unit: "min")
        case .distance: HealthKitSource(quantityIdentifier: "HKQuantityTypeIdentifierDistanceWalkingRunning", unit: "km")
        case .calories: HealthKitSource(quantityIdentifier: "HKQuantityTypeIdentifierActiveEnergyBurned", unit: "kcal")
        }
    }

    /// The SF Symbol drawn next to the figure, the same on every screen.
    /// `FouleeIcon` re-exports these names for the app's own views.
    public var glyph: String {
        switch self {
        case .steps: "shoe"
        case .minutes: "timer"
        case .distance: "location"
        case .calories: "flame.fill"
        }
    }

    /// Title of the card and the stats screen.
    public var title: String {
        switch self {
        case .steps: kitText("Pas")
        case .minutes: kitText("Minutes")
        // The day's distance is Santé's walking and running distance alone
        // (#1025): a ride or a swim is not in it, so the tile says so.
        case .distance: kitText("À pied")
        case .calories: kitText("Calories")
        }
    }

    /// The title where there is room for it, a stats screen's: « Distance à
    /// pied » rather than « À pied » (#1025).
    public var fullTitle: String {
        self == .distance ? kitText("Distance à pied") : title
    }

    /// Short unit shown after a value (`5 391 pas`, `4,2 km`, `2.6 mi`, …):
    /// the distance's is the region's, like the figure of
    /// `formatted(_:locale:)` it is written beside.
    public var unit: String {
        switch self {
        case .steps: kitText("pas")
        case .minutes: "min"
        case .distance: UnitSystem.current.distance.symbol
        case .calories: "kcal"
        }
    }

    /// Distance is the only fractional metric.
    public var fractionDigits: Int { self == .distance ? 1 : 0 }

    /// Format a value in this metric's display unit, without the unit suffix
    /// (`5 391`, `4,2`), in `locale`'s numerals. A distance is given in
    /// kilometres, as it is stored, and written in the unit of `locale`'s
    /// system. Fractional metrics keep their
    /// own precision; whole-number metrics use thousands grouping. The branch
    /// follows `fractionDigits`, so a new fractional metric needs no change here.
    public func formatted(_ value: Double, locale: Locale = .app) -> String {
        guard fractionDigits > 0 else { return Int(value.rounded()).groupedText(locale: locale) }
        guard self == .distance else { return value.decimalText(fractionDigits: fractionDigits, locale: locale) }
        return distanceValue(km: value, fractionDigits: fractionDigits, units: UnitSystem(locale: locale), locale: locale)
    }

    /// The short form for a tight Lock Screen circle or complication: a whole
    /// count past a thousand as `8,2k`, the rest as `formatted`.
    public func compactText(_ value: Double, locale: Locale = .app) -> String {
        guard fractionDigits == 0, value >= 1_000 else { return formatted(value, locale: locale) }
        return (value / 1_000).decimalText(locale: locale) + "k"
    }

    /// `value` as a chart plots it: a distance, stored in kilometres, in the
    /// region's unit, so the graduations the chart picks fall on round miles
    /// where miles are counted. The other metrics as they are.
    public func plotted(_ value: Double, units: UnitSystem = .current) -> Double {
        self == .distance ? value / units.distance.kilometres : value
    }

    /// A chart axis graduation (issue #370), from a value as `plotted(_:units:)`
    /// gives it: the bare figure, but minutes as a duration, `2 h` rather
    /// than `120`.
    public func axisText(_ value: Double) -> String {
        switch self {
        case .minutes: durationText(minutes: Int(value.rounded()))
        // Already in the region's unit: written, not converted again.
        case .distance: value.decimalText(fractionDigits: fractionDigits)
        case .steps, .calories: formatted(value)
        }
    }

    /// Same, with the unit appended (`5 391 pas`, `4,2 km`) — and minutes as
    /// a duration, `1 h 05` rather than `65 min` (issue #366).
    public func formattedWithUnit(_ value: Double) -> String {
        guard self != .minutes else { return durationText(minutes: Int(value.rounded())) }
        return "\(formatted(value)) \(unit)"
    }

    /// The figure as VoiceOver says it (issue #600): « 4,2 kilomètres »,
    /// « 320 kilocalories », « 32 minutes ». The written units are spelled
    /// out letter by letter — « k m », « k cal ».
    public func spokenText(_ value: Double, locale: Locale = .app) -> String {
        switch self {
        case .steps:
            kitText("\(formatted(value, locale: locale)) pas", locale: locale)
        case .minutes:
            spokenDurationText(minutes: Int(value.rounded()), locale: locale)
        case .distance:
            spokenDistanceText(km: value, units: UnitSystem(locale: locale), locale: locale)
        case .calories:
            Measurement(value: value.rounded(), unit: UnitEnergy.kilocalories).formatted(spoken(fractionDigits: 0...0, locale))
        }
    }

    /// « 8 240 pas sur 10 000 pas », « 32 minutes sur 30 minutes »: the
    /// written « 8 240 / 10 000 pas » reads its slash aloud (issue #600).
    public func spokenText(_ value: Double, goal: Double, locale: Locale = .app) -> String {
        kitText("\(spokenText(value, locale: locale)) sur \(spokenText(goal, locale: locale))", locale: locale)
    }

    private func spoken<U: Dimension>(
        fractionDigits: ClosedRange<Int>,
        _ locale: Locale
    ) -> Measurement<U>.FormatStyle {
        .measurement(width: .wide, usage: .asProvided, numberFormatStyle: .number.precision(.fractionLength(fractionDigits)))
            .locale(locale)
    }
}
