import FouleeDomain
@testable import Foulee

/// The session a state holds, for `try #require` (#1076): `nil` in any
/// other state.
extension ActiveSessionStore.State {
    var activeSession: SessionRecord? {
        if case .active(let session) = self { session } else { nil }
    }

    var pausedSession: SessionRecord? {
        if case .paused(let session) = self { session } else { nil }
    }

    var finishedSession: SessionRecord? {
        if case .finished(let session) = self { session } else { nil }
    }
}
