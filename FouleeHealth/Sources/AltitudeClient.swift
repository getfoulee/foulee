@preconcurrency import CoreMotion
import FouleeDomain
import Foundation

/// The barometer during an outing, on the iPhone and the watch alike (issues
/// #535, #564, #726): the cumulative climb and descent in metres, each time
/// they change.
///
/// The one adapter of `CMAltimeter` in the repository. `ElevationAccumulator`
/// turns the relative altitude into a climb and a descent, the barometer's
/// noise left out, and where the device has it the GPS-corrected absolute
/// altitude keeps the barometer from drifting (#1287). Both readings come on
/// one serial queue of their own, off the main thread (#1481), so the
/// accumulator they share sees them one at a time, on one clock
/// (`CMLogItem.timestamp`). Needs `NSMotionUsageDescription`, which
/// the pedometer already declares.
nonisolated public struct AltitudeClient: Sendable {
    /// Opens the barometer for one outing. Ending the iteration closes it.
    public var updates: @Sendable () -> AsyncStream<Elevation>

    public init(updates: @escaping @Sendable () -> AsyncStream<Elevation>) {
        self.updates = updates
    }

    /// The real one. No barometer — an older device, a simulator — is no
    /// climb, not a failure: the outing records everything else.
    public static let live = AltitudeClient {
        AsyncStream { continuation in
            guard CMAltimeter.isRelativeAltitudeAvailable() else {
                continuation.finish()
                return
            }
            let altimeter = CMAltimeter()
            let queue = OperationQueue()
            queue.maxConcurrentOperationCount = 1
            queue.name = "com.eno33.foulee.altimeter"
            var accumulator = ElevationAccumulator()
            altimeter.startRelativeAltitudeUpdates(to: queue) { data, _ in
                guard let data else { return }
                continuation.yield(accumulator.add(relativeAltitude: data.relativeAltitude.doubleValue, at: data.timestamp))
            }
            if CMAltimeter.isAbsoluteAltitudeAvailable() {
                altimeter.startAbsoluteAltitudeUpdates(to: queue) { data, _ in
                    guard let data else { return }
                    continuation.yield(accumulator.add(absoluteAltitude: data.altitude, accuracy: data.accuracy, at: data.timestamp))
                }
            }
            continuation.onTermination = { _ in
                altimeter.stopRelativeAltitudeUpdates()
                altimeter.stopAbsoluteAltitudeUpdates()
            }
        }
    }

    /// No barometer at all: the tests, which date the climb themselves.
    public static let inert = AltitudeClient { AsyncStream { $0.finish() } }
}
