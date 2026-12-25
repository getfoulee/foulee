import Foundation

/// The units a figure is written and said in. What is stored and exchanged
/// stays metric (`distanceKm`, `waterML`, `loadKilograms`, HealthKit, the
/// watch and Garmin messages): only the text shown or spoken is converted.
///
/// It follows the region alone, with no setting of its own: a helper that
/// takes a `locale` reads the system from it, the others from `current`.
nonisolated public enum UnitSystem: Sendable, CaseIterable {
    case metric
    case us
    case uk

    /// The system `Locale.measurementSystem` gives for `locale`: its
    /// region's.
    public init(locale: Locale) {
        switch locale.measurementSystem {
        case .us: self = .us
        case .uk: self = .uk
        default: self = .metric
        }
    }

    /// The system of `Locale.app`: the device's region.
    public static let current = UnitSystem(locale: .app)

    /// The unit of each quantity in one system.
    nonisolated private struct Units: Sendable {
        let distance: DistanceUnit
        let climb: ClimbUnit
        let load: LoadUnit
        let volume: VolumeUnit
    }

    /// The one table of units, system by system.
    private var units: Units {
        switch self {
        case .metric: Units(distance: .kilometres, climb: .metres, load: .kilograms, volume: .litres)
        case .us: Units(distance: .miles, climb: .feet, load: .pounds, volume: .fluidOunces)
        // A choice the owner may revisit: British roads are in miles and
        // hills in feet, gyms and bottles in kilograms and litres.
        case .uk: Units(distance: .miles, climb: .feet, load: .kilograms, volume: .litres)
        }
    }

    public var distance: DistanceUnit { units.distance }
    public var climb: ClimbUnit { units.climb }
    var load: LoadUnit { units.load }
    var volume: VolumeUnit { units.volume }
}

/// What a distance, a pace and a speed are counted in.
nonisolated public enum DistanceUnit: Sendable {
    case kilometres
    case miles

    public var symbol: String {
        switch self {
        case .kilometres: "km"
        case .miles: "mi"
        }
    }

    /// What a speed is written in: « km/h », « mph ».
    public var speedSymbol: String {
        switch self {
        case .kilometres: "km/h"
        case .miles: "mph"
        }
    }

    /// One of this unit in kilometres: a mile is 1 609.344 m.
    var kilometres: Double {
        switch self {
        case .kilometres: 1
        case .miles: 1.609_344
        }
    }

    /// One of this unit in metres: the length of a split, a kilometre or a
    /// mile.
    public var meters: Double {
        switch self {
        case .kilometres: 1_000
        case .miles: 1_609.344
        }
    }

    /// « kilomètres », « miles »: the unit named in a sentence.
    public func pluralName(locale: Locale = .app) -> String {
        switch self {
        case .kilometres: kitText("kilomètres", locale: locale)
        case .miles: kitText("miles", locale: locale)
        }
    }

    /// « kilomètre », « mile ».
    public func singularName(locale: Locale = .app) -> String {
        switch self {
        case .kilometres: kitText("kilomètre", locale: locale)
        case .miles: kitText("mile", locale: locale)
        }
    }

    /// « Kilomètres », « Miles »: the title of a list of splits.
    public func splitsTitle(locale: Locale = .app) -> String {
        switch self {
        case .kilometres: kitText("Kilomètres", locale: locale)
        case .miles: kitText("Miles", locale: locale)
        }
    }

    /// « Kilomètre 3 », « Mile 3 »: one split, or its mark on a map.
    public func splitTitle(_ number: Int, locale: Locale = .app) -> String {
        switch self {
        case .kilometres: kitText("Kilomètre \(number)", locale: locale)
        case .miles: kitText("Mile \(number)", locale: locale)
        }
    }

    var dimension: UnitLength {
        switch self {
        case .kilometres: .kilometers
        case .miles: .miles
        }
    }
}

/// What a climb and a descent are counted in.
nonisolated public enum ClimbUnit: Sendable {
    case metres
    case feet

    public var symbol: String {
        switch self {
        case .metres: "m"
        case .feet: "ft"
        }
    }

    /// One of this unit in metres: a foot is 0.3048 m.
    var metres: Double {
        switch self {
        case .metres: 1
        case .feet: 0.304_8
        }
    }
}

/// What a load is counted in.
nonisolated enum LoadUnit: Sendable {
    case kilograms
    case pounds

    var symbol: String {
        switch self {
        case .kilograms: "kg"
        case .pounds: "lb"
        }
    }

    /// One of this unit in kilograms: a pound is 0.45359237 kg.
    var kilograms: Double {
        switch self {
        case .kilograms: 1
        case .pounds: 0.453_592_37
        }
    }

    var dimension: UnitMass {
        switch self {
        case .kilograms: .kilograms
        case .pounds: .pounds
        }
    }

    /// `kilograms` in this unit, as it is stated: a kilogram figure as
    /// stored, pounds to the nearest half, the smallest plate a gym has.
    func stated(kilograms: Double) -> Double {
        switch self {
        case .kilograms: kilograms
        case .pounds: (kilograms / self.kilograms * 2).rounded() / 2
        }
    }
}

/// What water is counted in: litres and millilitres, or US fluid ounces.
nonisolated enum VolumeUnit: Sendable {
    case litres
    case fluidOunces

    /// What a day's water is written in: « L », « fl oz ».
    var symbol: String {
        switch self {
        case .litres: "L"
        case .fluidOunces: "fl oz"
        }
    }

    /// The millilitres of `fluidOunces` whole US fluid ounces, to the
    /// millilitre: what is stored for an amount entered in ounces, and it
    /// reads back as the same ounces.
    static func millilitres(fluidOunces: Int) -> Int {
        Int((Double(fluidOunces) * millilitresPerFluidOunce).rounded())
    }

    /// A US fluid ounce in millilitres.
    static let millilitresPerFluidOunce = 29.573_529_562_5

    /// `millilitres` in whole US fluid ounces.
    static func fluidOunces(millilitres: Int) -> Int {
        Int((Double(millilitres) / millilitresPerFluidOunce).rounded())
    }
}
