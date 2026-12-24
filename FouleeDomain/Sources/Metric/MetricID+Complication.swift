import Foundation

/// The « Statistique » widget and watch complication show one metric at a
/// time (#774).
/// Its gauge goal and the figure it reads from the widgets' snapshot live
/// here, so the phone's goals reach the wrist and a test on macOS catches a
/// unit or goal regression.
nonisolated extension MetricID {
    /// The goal the circular gauge fills towards: the one set on the iPhone
    /// when it has synced, the app's default before that. 0 means no gauge
    /// (distance and calories have no goal).
    public func gaugeGoal(syncedFrom payload: WatchSyncPayload?) -> Double {
        gaugeGoal(
            stepsGoal: payload?.stepsGoal ?? WatchSyncPayload.defaultStepsGoal,
            minutesGoal: payload?.minutesGoal ?? WatchSyncPayload.defaultMinutesGoal
        )
    }

    /// The goal a gauge of this metric fills towards, out of the day's two
    /// goals; 0 for a metric without one.
    public func gaugeGoal(stepsGoal: Int, minutesGoal: Int) -> Double {
        switch self {
        case .steps: Double(stepsGoal)
        case .minutes: Double(minutesGoal)
        case .distance, .calories: 0
        }
    }

    /// Today's figure of this metric in the snapshot the widgets read, in its
    /// display unit.
    public func value(in snapshot: WidgetSnapshot) -> Double {
        switch self {
        case .steps: Double(snapshot.steps)
        case .minutes: Double(snapshot.minutes)
        case .distance: snapshot.distanceKm
        case .calories: Double(snapshot.calories)
        }
    }
}
