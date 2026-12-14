import FouleeDomain
import HealthKit

/// The time `workout` spent in each heart-rate zone (#1056), as HealthKit
/// computed it for a workout a builder wrote. `nil` before iOS 27 or when it
/// computed none, such as for a workout another app saved whole.
nonisolated func heartRateZones(of workout: HKWorkout) -> HeartRateZones? {
    guard #available(iOS 27, *), let group = workout.zoneGroup(for: HKQuantityType(.heartRate)) else { return nil }
    let bpm = HKUnit.count().unitDivided(by: .minute())
    let durations = Dictionary(group.zoneDurations.map { ($0.zone.index, $0.duration) }, uniquingKeysWith: +)
    let zones = group.configuration.zones
        .sorted { $0.index < $1.index }
        .enumerated()
        .map { offset, zone in
            HeartRateZones.Zone(
                number: offset + 1,
                lowerBPM: zone.minimum.map { Int($0.doubleValue(for: bpm).rounded()) },
                upperBPM: zone.maximum.map { Int($0.doubleValue(for: bpm).rounded()) },
                seconds: durations[zone.index] ?? 0
            )
        }
    return HeartRateZones(zones: zones)
}
