import Testing
import UserNotifications
@testable import Foulee

/// Réglages reads what iOS allows (issue #394); `AccessStoreTests` covers
/// the reading and the asking.
@Suite("Notification permission")
struct NotificationPermissionTests {
    @Test("Every system status maps to what the page must show", arguments: [
        (UNAuthorizationStatus.notDetermined, NotificationPermission.notDetermined),
        (.denied, .denied),
        (.authorized, .allowed),
        (.provisional, .allowed),
        (.ephemeral, .allowed)
    ] as [(UNAuthorizationStatus, NotificationPermission)])
    func mapping(status: UNAuthorizationStatus, expected: NotificationPermission) {
        #expect(NotificationPermission(status) == expected)
    }
}
