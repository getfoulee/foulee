/// Where a session stands, as its haptics see it (#919): the iPhone and the
/// watch name its changes the same way, so each change feels the same on both.
nonisolated public enum SessionPhase: Equatable, Sendable {
    case idle
    case running
    case paused
    /// « Arrêter » touched: saving or saved.
    case ended

    /// What a change from `old` to `self` is, `nil` when it is none of the
    /// four a session has (a reset back to idle, say).
    public func change(from old: SessionPhase) -> SessionChange? {
        switch (old, self) {
        case (.idle, .running): .start
        case (.running, .paused): .pause
        case (.paused, .running): .resume
        case (.running, .ended), (.paused, .ended): .end
        default: nil
        }
    }
}

/// The four moments of a session that a haptic marks (#919).
nonisolated public enum SessionChange: Equatable, Sendable {
    case start
    case pause
    case resume
    case end
}
