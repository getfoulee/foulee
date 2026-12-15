import FouleeDomain
import HealthKit

@available(iOS 27, watchOS 27, *)
nonisolated public extension HeartRateZones.Zone {
    /// HealthKit's heart-rate zones, numbered from 1 in their order, with their
    /// bounds in whole beats per minute and the time spent in each (#1056,
    /// #1178). Shared by the iPhone's detail and the watch's live curve.
    static func zones(of configuration: HKWorkoutZoneConfiguration, durations: [Int: TimeInterval] = [:]) -> [Self] {
        let bpm = HKUnit.count().unitDivided(by: .minute())
        return configuration.zones
            .sorted { $0.index < $1.index }
            .enumerated()
            .map { offset, zone in
                Self(
                    number: offset + 1,
                    lowerBPM: zone.minimum.flatMap { wholeBPM($0, unit: bpm) },
                    upperBPM: zone.maximum.flatMap { wholeBPM($0, unit: bpm) },
                    seconds: durations[zone.index] ?? 0
                )
            }
    }
}

/// A bound in whole beats per minute; `nil` for a value another app wrote
/// that no `Int` can hold, rather than a crash.
nonisolated private func wholeBPM(_ quantity: HKQuantity, unit: HKUnit) -> Int? {
    let value = quantity.doubleValue(for: unit).rounded()
    return value.isFinite && abs(value) < 10_000 ? Int(value) : nil
}
