import Dependencies
import FouleeDomain
import Foundation

/// The phone's session as the wrist is told of it (issue #342), as an
/// injectable struct-of-closures.
///
/// Fire-and-forget on purpose: nothing on the phone waits for the wrist — a
/// walk is never held up by a watch that is off, unpaired or out of range.
nonisolated struct WatchLiveClient: Sendable {
    /// The session's latest state, or `nil` once there is none: a change
    /// of phase, kept in the context for a wrist that opens the app later.
    var publish: @Sendable (SessionSnapshot?) -> Void
    /// The same phase retold with fresh figures (#1039): live only, the
    /// context left as it is.
    var retell: @Sendable (SessionSnapshot) -> Void = { _ in }
    /// Whether a wrist listens right now (#1480): without one, the retold
    /// snapshot is not even built.
    var isListening: @Sendable () -> Bool = { true }
    /// Whether that wrist keeps the route it holds when a snapshot comes
    /// without one (`PhoneSessionKey.keepsRoute`). A watch build before it
    /// does not, and is told the route every time.
    var keepsRoute: @Sendable () -> Bool = { false }
}

nonisolated extension WatchLiveClient: DependencyKey {
    static let liveValue = WatchLiveClient(
        publish: { PhoneWatchSync.shared.publish(session: $0) },
        retell: { PhoneWatchSync.shared.send(session: $0) },
        isListening: { PhoneWatchSync.isWristReachable },
        keepsRoute: { PhoneWatchSync.wristKeepsRoute }
    )
    static let previewValue = WatchLiveClient { _ in }
    static let testValue = previewValue
}

nonisolated extension DependencyValues {
    var watchLive: WatchLiveClient {
        get { self[WatchLiveClient.self] }
        set { self[WatchLiveClient.self] = newValue }
    }
}
