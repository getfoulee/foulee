import FouleeDomain
import HealthKit

nonisolated extension SessionActivity {
    /// The `HKWorkoutConfiguration.activityType` to stamp on the workout.
    ///
    /// The single place the app decides what Santé will show for a session.
    /// Both writers go through it — `HealthWorkoutsClient.saveWorkout` on the phone
    /// and `WatchWorkoutStore.beginSession` on the watch — so there is no
    /// activity literal left next to either builder (issue #223).
    ///
    /// Separate file from `SessionActivity` so the enum itself stays
    /// HealthKit-free, the same split `HealthWorkoutsClient` / `HealthWorkoutsClient+Live`
    /// already uses: the type travels through preferences, the sync payload and
    /// the walk model, none of which should drag the framework behind them.
    public var hkActivityType: HKWorkoutActivityType {
        sport.hkActivityType
    }

    /// The way back, for reading a segment HealthKit recorded (issue #250).
    ///
    /// Optional, and no `default` case folded into `.walking`: a session can
    /// carry activities this app did not open — watchOS adds some of its own —
    /// and naming one of them « marche » would put time nobody spent walking
    /// into a total on screen. Unnameable means unread.
    public init?(_ hkActivityType: HKWorkoutActivityType) {
        guard let sport = SportID(hkActivityType) else { return nil }
        self.init(sport: sport)
    }

    /// The sport a configuration asks for, as the iPhone built it to start
    /// the watch (#283, #1685).
    ///
    /// Several sports share a HealthKit type: the two swims, the three runs,
    /// the two rides. The configuration tells the swims apart by where they
    /// happen, and the others by indoors or outdoors; a trail, a run like
    /// any other for HealthKit, still arrives as a run.
    public init?(_ configuration: HKWorkoutConfiguration) {
        let sharing = SportID.allCases.filter { $0.hkActivityType == configuration.activityType }
        let sport: SportID? = if configuration.activityType == .swimming {
            sharing.first { $0.descriptor.countsPoolLengths == (configuration.swimmingLocationType != .openWater) }
        } else {
            sharing.first { ($0.descriptor.location == .indoor) == (configuration.locationType == .indoor) }
        }
        guard let sport = sport ?? sharing.first else { return nil }
        self.init(sport: sport)
    }
}
