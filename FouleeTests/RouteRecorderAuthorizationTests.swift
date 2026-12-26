@preconcurrency import CoreLocation
import Testing
@testable import FouleeHealth

/// A manager whose status the test sets, and that never shows iOS's alert.
nonisolated private final class AskedManager: CLLocationManager, @unchecked Sendable {
    var status = CLAuthorizationStatus.notDetermined
    private(set) var requests = 0

    override var authorizationStatus: CLAuthorizationStatus { status }
    override func requestWhenInUseAuthorization() { requests += 1 }
}

/// The position request, answered through CoreLocation's own delegate call
/// rather than the table behind it (`Access.answer`).
@Suite("Route recorder, the position request")
struct RouteRecorderAuthorizationTests {
    @Test("CoreLocation's call before the user has answered leaves the request waiting", arguments: [
        (CLAuthorizationStatus.authorizedWhenInUse, true), (.denied, false)
    ])
    func waitsForTheAnswer(status: CLAuthorizationStatus, granted: Bool) async {
        let manager = AskedManager()
        let recorder = RouteRecorder(manager: manager)
        var answer: Bool?
        let asking = Task { answer = await recorder.requestAuthorization() }
        await waitUntil { manager.requests == 1 }

        // As the request is raised: the alert is up, nothing is decided.
        recorder.locationManagerDidChangeAuthorization(manager)
        await drainMainActor()
        #expect(answer == nil)

        manager.status = status
        recorder.locationManagerDidChangeAuthorization(manager)
        await waitUntil { answer != nil }
        #expect(answer == granted)
        await asking.value
    }
}
