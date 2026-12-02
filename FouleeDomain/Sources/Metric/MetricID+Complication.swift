import Foundation

/// The « Statistique » widget and watch complication show one metric at a
/// time (#774).
/// Its gauge goal and the routing of its single figure through the widget
/// projection live here, so the phone's goals reach the wrist and a test on
/// macOS catches a unit or goal regression.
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

    /// Today's single figure, in this metric's display unit, placed in the
    /// projection slot that matches it. Only steps get a moving projection;
    /// minutes would need the steps pace (a second HealthKit query) to be
    /// honest, so they stay flat like distance and calories.
    public func complicationCounters(value: Double, goal: Double) -> WidgetCounters {
        switch self {
        case .steps:
            WidgetCounters(steps: Int(value), stepsGoal: Int(goal), minutes: 0, minutesGoal: 0)
        case .minutes:
            WidgetCounters(steps: 0, stepsGoal: 0, minutes: Int(value), minutesGoal: Int(goal))
        case .distance:
            WidgetCounters(steps: 0, stepsGoal: 0, minutes: 0, minutesGoal: 0, distanceKm: value)
        case .calories:
            WidgetCounters(steps: 0, stepsGoal: 0, minutes: 0, minutesGoal: 0, calories: Int(value))
        }
    }

    /// This metric's figure read back from one projected point.
    public func value(at point: WidgetProjectedValue) -> Double {
        switch self {
        case .steps: Double(point.steps)
        case .minutes: Double(point.minutes)
        case .distance: point.distanceKm
        case .calories: Double(point.calories)
        }
    }
}
