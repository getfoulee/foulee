import Foundation

/// How a set's reps and load are entered on the wrist (#877).
nonisolated public enum StrengthEntry {
    public static let repsRange: ClosedRange<Int> = 0...200
    public static let loadRange: ClosedRange<Double> = 0...500
    /// The reps offered for a first set, before any was entered.
    public static let defaultReps = 10
    /// The steps the load can move by, from small dumbbells to plates.
    public static let loadSteps: [Double] = [0.5, 1, 2.5, 5]
}

nonisolated public extension StrengthEquipment {
    /// The step the load moves by at each turn of the crown: plates go by
    /// 2.5 kg, dumbbells by 0.5 kg (#877).
    var loadStep: Double {
        switch self {
        case .barbell, .machine, .cable: 2.5
        case .kettlebell: 2
        case .dumbbell: 0.5
        case .bodyweight, .other: 1
        }
    }

    /// The load offered for a first set, before any was entered; `nil` at
    /// body weight.
    var defaultLoad: Double? {
        switch self {
        case .barbell: 20
        case .dumbbell, .kettlebell: 8
        case .machine, .cable: 20
        case .bodyweight: nil
        case .other: 10
        }
    }
}

/// « 40 kg », « 22,5 kg »: a load as the wrist and the iPhone write it (#877);
/// « 49.5 lb », to the nearest half pound, where the system of `locale`
/// counts in pounds.
nonisolated public func loadText(kilograms: Double, locale: Locale = .app) -> String {
    loadText(kilograms: kilograms, units: UnitSystem(locale: locale), locale: locale)
}

/// `loadText(kilograms:locale:)` in `units`.
nonisolated func loadText(kilograms: Double, units: UnitSystem, locale: Locale = .app) -> String {
    let load = units.load
    let value = load.stated(kilograms: kilograms).formatted(.number.precision(.fractionLength(0...1)).locale(locale))
    return "\(value)\u{00A0}\(load.symbol)"
}

/// « 22,5 kilogrammes », « 49.5 pounds », as VoiceOver says it: the figure
/// that is written, in the unit that is written.
nonisolated public func spokenLoadText(kilograms: Double, locale: Locale = .app) -> String {
    spokenLoadText(kilograms: kilograms, units: UnitSystem(locale: locale), locale: locale)
}

/// `spokenLoadText(kilograms:locale:)` in `units`.
nonisolated func spokenLoadText(kilograms: Double, units: UnitSystem, locale: Locale = .app) -> String {
    let load = units.load
    return Measurement(value: load.stated(kilograms: kilograms), unit: load.dimension).formatted(
        .measurement(width: .wide, usage: .asProvided, numberFormatStyle: .number.precision(.fractionLength(0...1)))
            .locale(locale)
    )
}

/// « 10 × 40 kg », « 12 reps », « 40 kg »: a set's details on one line; `nil`
/// when none was entered.
nonisolated public func setText(reps: Int?, loadKilograms: Double?, locale: Locale = .app) -> String? {
    switch (reps, loadKilograms) {
    case (let reps?, let load?): "\(reps)\u{00A0}×\u{00A0}\(loadText(kilograms: load, locale: locale))"
    case (let reps?, nil): kitText("\(reps) répét.", locale: locale)
    case (nil, let load?): loadText(kilograms: load, locale: locale)
    case (nil, nil): nil
    }
}
