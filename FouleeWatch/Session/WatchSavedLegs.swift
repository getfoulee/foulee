import FouleeDomain
@preconcurrency import HealthKit

/// The legs of an outing Santé already holds, read back when a session left
/// running is picked up (issue #554), and the builder reads `ingest` makes.
///
/// The session itself is `WorkoutEngine`'s, shared with the iPhone (#730);
/// what is here only the watch does, because only the watch splits an outing
/// into legs.
extension WatchWorkoutSegment {
    /// The legs Santé already holds for `outingID`, oldest first, with the
    /// totals the screen sums. `nil` on a failed read: the outing goes on
    /// from the leg in flight, and nothing is concluded about what Santé
    /// holds.
    static func saved(of outingID: UUID) async -> [WatchWorkoutSegment]? {
        let predicate = HKQuery.predicateForObjects(
            withMetadataKey: FouleeWorkoutMetadata.outingID,
            allowedValues: [outingID.uuidString]
        )
        let descriptor = HKSampleQueryDescriptor(
            predicates: [.workout(predicate)],
            sortDescriptors: [SortDescriptor(\.startDate)]
        )
        guard let workouts = try? await descriptor.result(for: HKHealthStore()) else { return nil }
        return workouts.map(segment(of:))
    }

    /// One saved leg as the store counts it.
    nonisolated static func segment(of workout: HKWorkout) -> WatchWorkoutSegment {
        func sum(_ identifier: HKQuantityTypeIdentifier, in unit: HKUnit) -> Double {
            workout.statistics(for: HKQuantityType(identifier))?.sumQuantity()?.doubleValue(for: unit) ?? 0
        }
        let activity = SessionActivity(workout.workoutActivityType) ?? .walking
        return WatchWorkoutSegment(
            id: workout.uuid,
            activity: activity,
            start: workout.startDate,
            end: workout.endDate,
            steps: Int(sum(.stepCount, in: .count())),
            distanceMeters: workout.distanceMeters(of: activity.sport) ?? 0,
            activeCalories: Int(sum(.activeEnergyBurned, in: .kilocalorie())),
            pausedDuration: max(0, workout.endDate.timeIntervalSince(workout.startDate) - workout.duration),
            averageHeartRate: workout.statistics(for: HKQuantityType(.heartRate))?.averageQuantity()?
                .doubleValue(for: HKUnit(from: "count/min"))
        )
    }
}

nonisolated extension HKWorkoutBuilder {
    /// What the builder has summed for `identifier` so far, or 0 before the
    /// first sample.
    func sum(of identifier: HKQuantityTypeIdentifier, in unit: HKUnit) -> Double {
        statistics(for: HKQuantityType(identifier))?.sumQuantity()?.doubleValue(for: unit) ?? 0
    }

    /// The latest discrete sample for `identifier` — `nil` until the sensor has
    /// spoken, which the screen shows as a dash rather than a zero.
    func mostRecent(of identifier: HKQuantityTypeIdentifier, in unit: HKUnit) -> Double? {
        statistics(for: HKQuantityType(identifier))?.mostRecentQuantity()?.doubleValue(for: unit)
    }

    /// The latest heart rate and when it was measured, so that it can expire;
    /// dated `now` when HealthKit gives the value without its date.
    func heartRateReading(at now: Date) -> HeartRateReading? {
        guard let statistics = statistics(for: HKQuantityType(.heartRate)),
              let bpm = statistics.mostRecentQuantity()?.doubleValue(for: HKUnit(from: "count/min"))
        else { return nil }
        return HeartRateReading(date: statistics.mostRecentQuantityDateInterval()?.end ?? now, bpm: Int(bpm))
    }

    /// The average of a discrete type so far, `nil` before the first sample.
    func average(of identifier: HKQuantityTypeIdentifier, in unit: HKUnit) -> Double? {
        statistics(for: HKQuantityType(identifier))?.averageQuantity()?.doubleValue(for: unit)
    }
}
