import FouleeDomain
import Foundation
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

    private(set) var accessRequests = 0
    private(set) var sumReads: [MetricID] = []
    private(set) var waterReads = 0
    private(set) var loggedGlasses: [Int] = []
    private(set) var observers: [@Sendable () -> Void] = []

    var health: WatchDayHealth {
        WatchDayHealth(
            isAvailable: { [self] in isAvailable },
            requestAccess: { [self] in accessRequests += 1 },
            waterWriteDenied: { [self] in writeDenied },
            sumToday: { [self] metric in
                sumReads.append(metric)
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
            observeWater: { [self] onChange in observers.append(onChange) }
        )
    }

    /// Santé tells every observer that the day's water changed.
    func waterChanged() {
        observers.forEach { $0() }
    }
}
