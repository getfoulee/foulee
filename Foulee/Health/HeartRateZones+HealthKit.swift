import FouleeDomain
import FouleeHealth
import HealthKit

/// The time `workout` spent in each heart-rate zone (#1056), as HealthKit
/// computed it for a workout a builder wrote. `nil` before iOS 27 or when it
/// computed none, such as for a workout another app saved whole.
nonisolated func heartRateZones(of workout: HKWorkout) -> HeartRateZones? {
    guard #available(iOS 27, *), let group = workout.zoneGroup(for: HKQuantityType(.heartRate)) else { return nil }
    let durations = Dictionary(group.zoneDurations.map { ($0.zone.index, $0.duration) }, uniquingKeysWith: +)
    return HeartRateZones(zones: HeartRateZones.Zone.zones(of: group.configuration, durations: durations))
}
