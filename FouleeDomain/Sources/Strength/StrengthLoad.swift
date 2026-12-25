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

/// A load as it is entered: in kilograms as it is stored, or in pounds where
/// the region counts in them (#1673). The steppers and the crown move the
/// figure of `entered(kilograms:)`, and what is stored is
/// `kilograms(entered:)`, which reads back as that figure.
nonisolated public struct LoadScale: Equatable, Sendable {
    let unit: LoadUnit

    public init(units: UnitSystem = .current) {
        unit = units.load
    }

    /// The loads that can be entered: 0 to 500 kg, 0 to 1 100 lb (499 kg).
    public var range: ClosedRange<Double> {
        switch unit {
        case .kilograms: StrengthEntry.loadRange
        case .pounds: 0...1_100
        }
    }

    /// The steps the wrist offers for the crown, small dumbbells to plates.
    public var steps: [Double] {
        switch unit {
        case .kilograms: StrengthEntry.loadSteps
        case .pounds: [1, 2.5, 5, 10]
        }
    }

    /// The step a piece of equipment moves by: plates go by 2.5 kg or 5 lb,
    /// dumbbells by 0.5 kg or 2.5 lb.
    public func step(for equipment: StrengthEquipment) -> Double {
        switch (unit, equipment) {
        case (.kilograms, _): equipment.loadStep
        case (.pounds, .barbell), (.pounds, .machine), (.pounds, .cable), (.pounds, .kettlebell): 5
        case (.pounds, .dumbbell), (.pounds, .bodyweight), (.pounds, .other): 2.5
        }
    }

    /// The step of an exercise whose equipment is not known: `kilograms`
    /// where the load is in kilograms, the pounds' step nearest to it
    /// otherwise.
    public func step(for equipment: StrengthEquipment?, else kilograms: Double) -> Double {
        if let equipment { return step(for: equipment) }
        return switch unit {
        case .kilograms: kilograms
        case .pounds: kilograms >= 2 ? 5 : 2.5
        }
    }

    /// The load offered where the equipment says none: 20 kg, or 45 lb, in
    /// kilograms as it is stored.
    public var fallbackLoad: Double {
        switch unit {
        case .kilograms: 20
        case .pounds: kilograms(entered: 45)
        }
    }

    /// The step and the least value of a machine's empty weight.
    public var emptyWeightStep: Double {
        switch unit {
        case .kilograms: 0.5
        case .pounds: 1
        }
    }

    /// The load offered for a first set, in kilograms as it is stored: 20 kg
    /// or 45 lb for a bar; `nil` at body weight.
    public func defaultLoad(for equipment: StrengthEquipment) -> Double? {
        switch unit {
        case .kilograms:
            return equipment.defaultLoad
        case .pounds:
            let pounds: Double? = switch equipment {
            case .barbell, .machine, .cable: 45
            case .dumbbell, .kettlebell, .other: 20
            case .bodyweight: nil
            }
            return pounds.map(kilograms(entered:))
        }
    }

    /// The stored kilograms as the figure that is entered: themselves, or
    /// pounds to the nearest half.
    public func entered(kilograms: Double) -> Double {
        unit.stated(kilograms: kilograms)
    }

    /// The kilograms to store for the figure entered.
    public func kilograms(entered: Double) -> Double {
        entered * unit.kilograms
    }

    /// The kilograms to store after a press of a stepper left the figure at
    /// `entered`. In pounds the figure lands on a multiple of `step`: a load
    /// first entered in kilograms (44 lb for 20 kg) joins the pounds' grid.
    /// In kilograms it is kept as it is.
    public func kilograms(stepped entered: Double, by step: Double) -> Double {
        switch unit {
        case .kilograms: entered
        case .pounds: kilograms(entered: min(max((entered / step).rounded() * step, range.lowerBound), range.upperBound))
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
