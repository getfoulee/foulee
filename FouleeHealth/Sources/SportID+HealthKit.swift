import FouleeDomain
import HealthKit

nonisolated extension SportID {
    /// The one mapping between a sport and HealthKit's activity type (#720).
    ///
    /// The kit keeps the raw values in `SportDescriptor` so it stays free of
    /// HealthKit (ADR 0007); every read and write in the apps goes through
    /// these two members, so a new sport is one descriptor and no `switch`.
    public var hkActivityType: HKWorkoutActivityType {
        // Every raw value in the table is a real case, pinned by
        // `SportIDHealthKitTests`; `.other` cannot be reached.
        HKWorkoutActivityType(rawValue: descriptor.healthKitActivityRawValue) ?? .other
    }

    public init?(_ hkActivityType: HKWorkoutActivityType) {
        self.init(healthKitActivityRawValue: hkActivityType.rawValue)
    }

    /// The quantities a workout of this sport sums its distance under: the
    /// cycling one for a ride (#749), the swimming one for a swim (#751),
    /// all three for a triathlon (#754), walking and running otherwise.
    public var distanceTypeIdentifiers: [HKQuantityTypeIdentifier] {
        switch descriptor.family {
        case .cycling: [.distanceCycling]
        case .swimming: [.distanceSwimming]
        case .onFoot, .training: [.distanceWalkingRunning]
        case .multisport: [.distanceSwimming, .distanceCycling, .distanceWalkingRunning]
        // Cross-country skiing has its own (#755); the slopes share one.
        case .snow: [self == .crossCountrySkiing ? .distanceCrossCountrySkiing : .distanceDownhillSnowSports]
        }
    }
}

nonisolated extension HKWorkoutBuilder {
    /// The distance the builder has summed so far for `sport`, every type it
    /// counts under added, in metres.
    public func distanceMeters(of sport: SportID) -> Double {
        sport.distanceTypeIdentifiers.reduce(0) { total, identifier in
            total + (statistics(for: HKQuantityType(identifier))?.sumQuantity()?.doubleValue(for: .meter()) ?? 0)
        }
    }
}

nonisolated extension HKWorkout {
    /// The distance a saved workout of `sport` covered, every type it counts
    /// under added, in metres; `nil` when it carries none.
    public func distanceMeters(of sport: SportID) -> Double? {
        let sums = sport.distanceTypeIdentifiers.compactMap {
            statistics(for: HKQuantityType($0))?.sumQuantity()?.doubleValue(for: .meter())
        }
        return sums.isEmpty ? nil : sums.reduce(0, +)
    }
}
