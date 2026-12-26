@preconcurrency import CoreLocation
import FouleeDomain

/// Continuous fix recorder that draws an outing's route — on the phone's map
/// sheet and on the watch's « Plan » page (issue #312).
///
/// One recorder for both platforms, in FouleeHealth with the other sensor
/// clients (#818): the accuracy rule and the stream lifetime are the parts
/// that can be got wrong, and two copies would be two chances to. It also owns the when-in-use authorization
/// request, so the app has a single place that asks.
///
/// Kept apart from the phone's weather lookup so a walk's high-accuracy
/// streaming never disturbs the kilometre-accuracy one-shot the weather card
/// relies on.
@MainActor
public final class RouteRecorder: NSObject, CLLocationManagerDelegate {
    public static let shared = RouteRecorder(manager: CLLocationManager())

    /// Fixes less precise than this are dropped before anything sees them.
    ///
    /// A fix reported 80 m off draws a spike on the map and, once routes reach
    /// Santé, adds distance that was never walked. 50 m keeps the fixes a watch
    /// gets under trees or between buildings while rejecting the cell-tower
    /// guesses CoreLocation hands out before GPS has locked.
    nonisolated public static let maximumHorizontalAccuracy: CLLocationAccuracy = 50

    private let manager: CLLocationManager
    private var authContinuation: CheckedContinuation<Bool, Never>?
    private var continuation: AsyncStream<CLLocation>.Continuation?
    /// Which stream `continuation` belongs to. A stream superseded by a newer
    /// one terminates *after* the newer one has begun; without this its
    /// termination would stop the newer stream's updates.
    private var streamID: UUID?
    private var acceptedFixes = 0
    private var rejectedFixes = 0
    /// The outing is paused by hand: the GPS is let go and no fix is kept.
    private var isPaused = false

    /// Metres between two fixes of a route: enough fidelity for a walk path.
    private static let recordingDistanceFilter: CLLocationDistance = 8
    /// Metres between two fixes during a pause: nobody reads them.
    private static let pausedDistanceFilter: CLLocationDistance = 1000

    /// Internal so a test can answer a request as CoreLocation does, through
    /// the delegate. The app has `shared` alone.
    init(manager: CLLocationManager) {
        self.manager = manager
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
        manager.distanceFilter = Self.recordingDistanceFilter
        manager.activityType = .fitness
        #if os(iOS)
        // With `.fitness`, iOS may suspend the updates of a phone that stands
        // still and resume them only after a large move: a ride's distance is
        // summed along the route, and the stretch in between would count 0.
        manager.pausesLocationUpdatesAutomatically = false
        #endif
    }

    /// Whether `location` is precise enough to belong on a route. A negative
    /// accuracy is CoreLocation's way of saying the fix is invalid.
    nonisolated public static func isUsable(_ location: CLLocation) -> Bool {
        location.horizontalAccuracy >= 0 && location.horizontalAccuracy <= maximumHorizontalAccuracy
    }

    /// Ask for when-in-use access if it has never been asked, and answer
    /// whether the app may read a position.
    public func requestAuthorization() async -> Bool {
        let status = manager.authorizationStatus
        guard status == .notDetermined else { return status.allowsLocation }
        return await withCheckedContinuation { continuation in
            // Supersede any in-flight auth request so its continuation can't leak.
            authContinuation?.resume(returning: false)
            authContinuation = continuation
            manager.requestWhenInUseAuthorization()
        }
    }

    /// Lowers what the route costs while the outing is paused by hand, and
    /// restores it at the resume. The manager keeps updating, at an accuracy
    /// the cell network answers without the GPS chip, so the same stream goes
    /// on; the fixes of a pause are dropped, neither kept nor counted.
    public func setPaused(_ paused: Bool) {
        isPaused = paused
        manager.desiredAccuracy = paused ? kCLLocationAccuracyThreeKilometers : kCLLocationAccuracyBest
        manager.distanceFilter = paused ? Self.pausedDistanceFilter : Self.recordingDistanceFilter
    }

    /// Stream usable fixes until the consumer stops iterating. Starting a new
    /// stream finishes the previous one.
    nonisolated public static func updates() -> AsyncStream<CLLocation> {
        let id = UUID()
        return AsyncStream { continuation in
            continuation.onTermination = { _ in
                Task { @MainActor in shared.end(id) }
            }
            Task { @MainActor in shared.begin(id, yielding: continuation) }
        }
    }

    private func begin(_ id: UUID, yielding continuation: AsyncStream<CLLocation>.Continuation) {
        self.continuation?.finish()
        self.continuation = continuation
        streamID = id
        acceptedFixes = 0
        rejectedFixes = 0
        manager.startUpdatingLocation()
    }

    private func end(_ id: UUID) {
        guard streamID == id else { return }
        manager.stopUpdatingLocation()
        continuation = nil
        streamID = nil
        // An outing stopped while paused leaves the next one at full accuracy.
        setPaused(false)
        // The one line that says, after an outing, whether the stream held —
        // the question no simulator answers for a wrist that went dark.
        FouleeLog.route.notice(
            "tracé terminé : \(self.acceptedFixes, privacy: .public) points retenus, \(self.rejectedFixes, privacy: .public) écartés"
        )
    }

    nonisolated public func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        // CoreLocation also calls this when the manager is created, and when
        // the request is raised, before the user has answered: the request
        // keeps waiting, so the outing's clock does not start under the alert.
        guard let granted = manager.authorizationStatus.access.answer else { return }
        Task { @MainActor in
            authContinuation?.resume(returning: granted)
            authContinuation = nil
            // A stream opened before the answer came in: updates requested
            // while undetermined are not guaranteed to resume on their own.
            if granted, continuation != nil {
                self.manager.startUpdatingLocation()
            }
        }
    }

    nonisolated public func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        let usable = locations.filter(Self.isUsable)
        let rejected = locations.count - usable.count
        Task { @MainActor in
            guard !isPaused else { return }
            acceptedFixes += usable.count
            rejectedFixes += rejected
            for location in usable { continuation?.yield(location) }
        }
    }

    nonisolated public func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        // `locationUnknown` is transient and CoreLocation keeps trying on its
        // own; anything else is worth a line, never a dead stream.
        if (error as? CLError)?.code == .locationUnknown { return }
        FouleeLog.route.error("tracé : \(error.localizedDescription, privacy: .public)")
    }
}
