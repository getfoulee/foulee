import Dependencies
import FouleeDomain
import Foundation

/// Where the Connect IQ snapshot enters the Today pass (issue #189), and the
/// hint shown to a Garmin-only setup whose day looks behind. Owned by
/// `TodayStore`.
struct TodayGarminOverlay {
    @Dependency(\.garminConnectIQ) private var garminConnectIQ
    @Dependency(\.date) private var date

    /// What the watch measured today, or nil when nothing speaks for today.
    var today: GarminSnapshotOverlay.Contribution? {
        garminConnectIQ.todayOverlay(date.now)
    }

    /// This pass's HealthKit metrics with the Garmin overlay folded in.
    ///
    /// `fetched` is nil when the metrics read was refused, and that decides
    /// everything: the overlay **rides the metrics leg**, exactly like the
    /// post-walk `PendingWalkTracker` one. A refused read stays `.zero` here,
    /// so `isMetricsKnown` is false and `TodayWidgetPublication` carries the
    /// stored counters forward untouched — a value only the watch measured can
    /// never reach the app group, the Watch or the widgets on its own (#201).
    /// The per-leg discipline of #200/#201 keeps exactly the shape it had.
    ///
    /// The merge itself — max per metric per day, never a sum, never written
    /// back into HealthKit — is `GarminSnapshotOverlay`. What the watch already
    /// measured today stays as a floor under the counters until local midnight,
    /// even once no fresh snapshot can replace it (`GarminSnapshotOverlay.Floor`).
    func metrics(_ fetched: HealthMetrics?) -> HealthMetrics {
        guard let fetched else { return .zero }
        return GarminSnapshotOverlay.merged(healthKit: fetched, overlay: today)
    }

    /// Garmin-only setup whose day looks behind — see `GarminFreshness`.
    ///
    /// Short-circuited on purpose: the freshness verdict is only computed
    /// once a Garmin source exists, so a refresh on an Apple-only setup
    /// decides nothing from the clock beyond the baseline's day stamp.
    func needsSyncHint(_ status: GarminStatus) -> Bool {
        status.hasGarminSource && GarminFreshness.needsSyncHint(status: status, now: date.now)
    }
}
