import FouleeDomain
@preconcurrency import WatchConnectivity
import WidgetKit

nonisolated extension Notification.Name {
    /// Posted (on the main actor) when fresh prefs arrive from the phone.
    static let watchSyncReceived = Notification.Name("watchSyncReceived")
}

/// Receives the phone's streak prefs and persists them so the watch computes
/// the same streak. Activate once at app launch.
///
/// `@unchecked Sendable` because an `NSObject` subclass can never be checked
/// `Sendable` (issue #405); it stores nothing — every callback
/// decodes and persists what it receives.
nonisolated final class WatchSyncReceiver: NSObject, WCSessionDelegate, @unchecked Sendable {
    static let shared = WatchSyncReceiver()

    func activate() {
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    func session(
        _ session: WCSession,
        activationDidCompleteWith activationState: WCSessionActivationState,
        error: Error?
    ) {
        // Pick up the latest context already queued at activation.
        store(session.receivedApplicationContext)
        // This build keeps the route it holds when the iPhone's session
        // comes without one: said once, in the context, so the iPhone stops
        // sending the whole route with every figure (#1585).
        if activationState == .activated {
            try? session.updateApplicationContext([PhoneSessionKey.keepsRoute: true])
        }
    }

    func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        store(applicationContext)
    }

    /// A live state of the phone's session (issue #342).
    /// A trace reached the iPhone (#727): its outgoing copy can go. Kept on a
    /// failure, where the system says nothing more will be tried — a later
    /// version could retry; today it is only a debugging aid.
    func session(_ session: WCSession, didFinish fileTransfer: WCSessionFileTransfer, error: Error?) {
        guard error == nil else {
            FouleeLog.session.error("trace non transmise : \(error?.localizedDescription ?? "", privacy: .public)")
            return
        }
        try? FileManager.default.removeItem(at: fileTransfer.file.fileURL)
    }

    func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        guard let data = message[PhoneSessionKey.snapshot] as? Data,
              let snapshot = try? JSONDecoder().decode(SessionSnapshot.self, from: data) else { return }
        Task { @MainActor in WatchPhoneSession.shared.receive(snapshot, at: .now) }
    }

    private func store(_ context: [String: Any]) {
        receivePhoneSession(context)
        // The routines prepared on the iPhone (#883) and the gyms with their
        // empty weights (#982), the newest kept.
        let routines = RoutineBook(transferUserInfo: context)
            .map { RoutineBookPreference.keep($0, in: WatchSyncStore.sharedDefaults) } ?? false
        let gyms = GymBook(transferUserInfo: context)
            .map { GymBookPreference.keep($0, in: WatchSyncStore.sharedDefaults) } ?? false
        let payload = (context["payload"] as? Data)
            .flatMap { try? JSONDecoder().decode(WatchSyncPayload.self, from: $0) }
        Task { @MainActor in
            // The iPhone resends its whole context at each change, its
            // session's included (#1039): only what changed is told.
            let previous = WatchSyncStore.read()
            let changed = payload.map { WatchSyncStore.keep($0) } ?? false
            guard changed || routines || gyms else { return }
            NotificationCenter.default.post(name: .watchSyncReceived, object: nil)
            if changed, let payload {
                // Only the complications that draw what changed: a setting
                // none of them reads costs no reload.
                for kind in WatchComplicationKind.kinds(changedFrom: previous, to: payload) {
                    WidgetCenter.shared.reloadTimelines(ofKind: kind)
                }
                // The reminder's « Rappelle-moi dans N min » follows the iPhone (#1068).
                WatchHydrationNotificationCenter.shared.configureCategory()
            }
        }
    }

    /// The phone's session from the context (issue #342). Read on every
    /// context, key present or not: the phone resends the whole context at
    /// each change, so an absent key is the phone saying « no session ».
    private func receivePhoneSession(_ context: [String: Any]) {
        let snapshot = (context[PhoneSessionKey.snapshot] as? Data)
            .flatMap { try? JSONDecoder().decode(SessionSnapshot.self, from: $0) }
        Task { @MainActor in WatchPhoneSession.shared.receive(snapshot, at: .now) }
    }
}
