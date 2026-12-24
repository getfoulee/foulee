@preconcurrency import CoreLocation
import FouleeDomain
import Foundation
@preconcurrency import HealthKit

// MARK: - Configuration and collection

nonisolated public extension WorkoutEngine {
    /// Open a session of `activity` at `date`, stamped with its sport (#744).
    ///
    /// The one way a session opens: HealthKit has no type for some sports (a
    /// trail is a run in Santé), so the stamp goes on at the start, where a
    /// session recovered after the app was killed can still read it.
    /// `pool` is the length a swim's laps are counted in (#751).
    @MainActor func startSession(
        of activity: SessionActivity,
        at date: Date,
        leg: OutingLeg?,
        delegate: (any WorkoutSessionDelegate)?,
        pool: PoolLength? = nil
    ) async throws -> WorkoutSessionHandle {
        let handle = try await startSession(Self.configuration(for: activity, pool: pool), date, leg, delegate)
        // Never a reason to lose the session: without it a trail reads back
        // as a run.
        let sport = activity.sport
        await handle.addMetadataBestEffort(what: "sport") { sport.workoutMetadata }
        return handle
    }

    /// The configuration HealthKit stamps a session of `activity` with: its
    /// type and where it happens, both from the sport's descriptor (ADR 0018).
    ///
    /// A swim is counted in a pool of `pool`'s length (#751), the standard one
    /// when none was chosen.
    static func configuration(for activity: SessionActivity, pool: PoolLength? = nil) -> HKWorkoutConfiguration {
        let configuration = HKWorkoutConfiguration()
        configuration.activityType = activity.hkActivityType
        switch activity.sport.descriptor.location {
        case .outdoor: configuration.locationType = .outdoor
        case .indoor: configuration.locationType = .indoor
        }
        if activity.sport.descriptor.countsPoolLengths {
            configuration.swimmingLocationType = .pool
            configuration.lapLength = HKQuantity(unit: .meter(), doubleValue: (pool ?? .standard).meters)
        } else if activity.sport.descriptor.family == .swimming {
            // Open water (#752): no pool, the GPS between strokes.
            configuration.swimmingLocationType = .openWater
        }
        return configuration
    }

    /// The pool `configuration` counts its lengths in, as
    /// `configuration(for:pool:)` wrote it; `nil` outside a pool. A session
    /// outlives the app with its configuration, so a recovered swim reads its
    /// pool back here.
    static func poolLength(of configuration: HKWorkoutConfiguration) -> PoolLength? {
        guard configuration.swimmingLocationType == .pool, let length = configuration.lapLength else { return nil }
        return PoolLength(meters: length.doubleValue(for: .meter()))
    }

    /// The quantity types a measuring session of `sport` collects, from the
    /// sensors its descriptor names.
    ///
    /// The single list a measuring path is built from: the data source
    /// enables exactly these, the store asks to share and read exactly these,
    /// and reads back exactly these. A type collected but not shareable makes
    /// `finishWorkout()` fail with an authorization error; a type read back
    /// but never collected is a counter frozen at 0 (#223).
    static func collectedTypes(for sport: SportID) -> [HKQuantityType] {
        let capabilities = sport.descriptor.capabilities
        var types: [HKQuantityType] = []
        if capabilities.contains(.steps) { types.append(HKQuantityType(.stepCount)) }
        // A bike sensor brings the distance indoors as well (#749).
        if capabilities.contains(.distance) || capabilities.contains(.cyclingSensors) {
            types += sport.distanceTypeIdentifiers.map { HKQuantityType($0) }
        }
        types.append(HKQuantityType(.activeEnergyBurned))
        types.append(HKQuantityType(.heartRate))
        if capabilities.contains(.cyclingSensors) {
            types += [.cyclingSpeed, .cyclingCadence, .cyclingPower].map { HKQuantityType($0) }
        }
        if capabilities.contains(.swimStrokes) { types.append(HKQuantityType(.swimmingStrokeCount)) }
        return types
    }

    /// The live data source for `configuration`, collecting what `collection`
    /// says.
    ///
    /// `.measured` force-enables `collectedTypes`. The source infers its types
    /// from the configuration, and for a walk it leaves step count out: the
    /// live « pas » counter stayed at 0 while distance and heart rate moved
    /// (#223). Enabling a type it would have inferred is a no-op; missing one
    /// silently zeroes a counter for a whole outing.
    ///
    /// `.nothing` turns off every type it would collect, which also keeps the
    /// workout from carrying a type the app was never allowed to share.
    @MainActor static func makeDataSource(
        healthStore: HKHealthStore,
        configuration: HKWorkoutConfiguration,
        collecting collection: WorkoutCollection
    ) -> HKLiveWorkoutDataSource {
        let source = HKLiveWorkoutDataSource(healthStore: healthStore, workoutConfiguration: configuration)
        switch collection {
        case .measured:
            let sport = SportID(configuration.activityType) ?? .walking
            for type in collectedTypes(for: sport) {
                source.enableCollection(for: type, predicate: nil)
            }
        case .nothing:
            for type in source.typesToCollect {
                source.disableCollection(for: type)
            }
        }
        return source
    }

    /// The configuration of a triathlon's stage (#754): its discipline's, the
    /// swim in open water, or a transition.
    static func configuration(for stage: TriathlonStage) -> HKWorkoutConfiguration {
        if let activity = stage.activity { return configuration(for: activity) }
        let configuration = HKWorkoutConfiguration()
        configuration.activityType = .transition
        configuration.locationType = .outdoor
        return configuration
    }

    /// The fixes that belong to a workout spanning `start...end`.
    static func routeFixes(_ fixes: [CLLocation], from start: Date, to end: Date) -> [CLLocation] {
        fixes.filter { $0.timestamp >= start && $0.timestamp <= end }
    }
}
