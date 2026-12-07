import FouleeDomain
import Foundation
@preconcurrency import WatchConnectivity

/// Sends a session's sets and interval steps to the iPhone (#881).
///
/// `transferUserInfo`, as `LastSportTransfer`: queued and delivered in the
/// background, even when the iPhone is out of reach when the session ends.
nonisolated enum SessionDetailTransfer {
    static func send(_ detail: SessionDetail) {
        guard WCSession.isSupported(), WCSession.default.activationState == .activated else {
            FouleeLog.session.error("détail de séance non envoyé : pas de liaison avec l'iPhone")
            return
        }
        WCSession.default.transferUserInfo(detail.transferUserInfo)
    }
}
