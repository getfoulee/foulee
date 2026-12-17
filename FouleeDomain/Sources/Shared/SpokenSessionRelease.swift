/// The safety net of the announcer giving the sound back (#1358).
///
/// The session is deactivated once the last line has been played out and the
/// output stopped. Should it still be refused as busy, the other apps would
/// never be told, and the music the watch's long-form route paused would stay
/// paused: the deactivation is tried again a few times, a little later each
/// time, until it is accepted or `waits` is spent (1.5 s).
nonisolated public struct SpokenSessionRelease: Sendable, Equatable {
    /// The wait before each new try once a deactivation is refused: five tries
    /// in all, the last 1.5 s after the first.
    public static let waits: [Duration] = [
        .milliseconds(200), .milliseconds(300), .milliseconds(400), .milliseconds(600),
    ]

    private var refusals = 0

    public init() {}

    /// The deactivation was refused: how long to wait before trying again,
    /// or `nil` when the tries are spent.
    public mutating func refused() -> Duration? {
        guard refusals < Self.waits.count else { return nil }
        defer { refusals += 1 }
        return Self.waits[refusals]
    }

    /// The tries made so far, for the log of the final failure.
    public var tries: Int { refusals + 1 }
}
