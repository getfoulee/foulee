import Dependencies
import Foundation

/// A clock that moves only when the test says so (issue #406).
///
/// `WatchWorkoutStore` dates every pause, leg and batch with its
/// `@Dependency(\.date)`, as the iPhone's stores do (#723). Handing it this one
/// makes a test's arithmetic exact: no bracket around `start`, no tolerance for
/// a slow runner.
nonisolated final class ManualClock: @unchecked Sendable {
    /// Where every clock starts: the `base` the store suites date their
    /// estimates and splits from.
    static let origin = Date(timeIntervalSince1970: 1_754_000_000)

    private let lock = NSLock()
    private var current = ManualClock.origin

    var now: Date {
        lock.withLock { current }
    }

    func advance(by interval: TimeInterval) {
        lock.withLock { current.addTimeInterval(interval) }
    }

    /// The store's `date` dependency, reading this clock.
    var date: DateGenerator {
        DateGenerator { [self] in now }
    }
}
