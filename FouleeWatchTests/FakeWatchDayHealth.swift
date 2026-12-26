import Dependencies
import FouleeDomain
import Foundation
import Testing
@testable import FouleeWatch

/// A Santé that answers what the test says and counts what it was asked (#789).
final class FakeWatchDayHealth {
    var isAvailable = true
    var writeDenied = false
    /// Today's sums by metric; a missing metric is a read HealthKit refused.
    var sums: [MetricID: Double] = [:]
    /// Today's water; nil is a read HealthKit refused.
    var water: Double?
    var logOutcome = WaterLogOutcome.logged(milliliters: 250)
    /// Whether Santé lets the last glass be taken back.
    var removes = true

    /// Runs in the middle of a load, as Santé reads the first sum: what
    /// lands while the day is being read.
    var duringLoad: (() -> Void)?

    private(set) var accessRequests = 0
    private(set) var sumReads: [MetricID] = []
    private(set) var waterReads = 0
    private(set) var loggedGlasses: [Int] = []
    private(set) var removals = 0
    private(set) var observers: [@Sendable () -> Void] = []

    var health: WatchDayHealth {
        WatchDayHealth(
            isAvailable: { [self] in isAvailable },
            requestAccess: { [self] in accessRequests += 1 },
            waterWriteDenied: { [self] in writeDenied },
            sumToday: { [self] metric in
                sumReads.append(metric)
                if let landing = duringLoad {
                    duringLoad = nil
                    landing()
                    // What it started runs before the load goes on.
                    for _ in 0..<20 { await Task.yield() }
                }
                return sums[metric]
            },
            waterToday: { [self] in
                waterReads += 1
                return water
            },
            logGlass: { [self] milliliters in
                loggedGlasses.append(milliliters)
                return logOutcome
            },
            removeLastGlass: { [self] in
                removals += 1
                return removes
            },
            observeWater: { [self] onChange in observers.append(onChange) }
        )
    }

    /// Santé tells every observer that the day's water changed.
    func waterChanged() {
        observers.forEach { $0() }
    }
}

extension WatchTodayStore {
    /// A store that shares nothing with the suites running beside it (#1136):
    /// a fake Santé, an empty defaults suite of its own instead of the App
    /// Group, and a private notification center for the hydration signals.
    ///
    /// The suite is never written to, so it leaves nothing on disk to remove.
    /// The store reads `clock`, which stands still until the test moves it.
    static func isolated(
        health: WatchDayHealth = FakeWatchDayHealth().health,
        notifications: NotificationCenter = NotificationCenter(),
        clock: ManualClock = ManualClock(),
        undoWindow: @escaping @Sendable (Duration) async -> Void = { _ in }
    ) throws -> WatchTodayStore {
        let suite = try #require(UserDefaults(suiteName: "watch-today-store-\(UUID().uuidString)"))
        return withDependencies { $0.date = clock.date } operation: {
            WatchTodayStore(health: health, defaults: suite, notifications: notifications, undoWindow: undoWindow)
        }
    }
}
