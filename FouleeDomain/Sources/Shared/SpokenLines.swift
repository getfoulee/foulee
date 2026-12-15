/// Counts the lines handed to the speech synthesizer and not yet finished or
/// cancelled, so the audio session is released only after the last one
/// (#1182): two announcements close together keep the music lowered between
/// them.
nonisolated public struct SpokenLines: Sendable {
    private var pending = 0

    public init() {}

    public mutating func begin() { pending += 1 }

    /// Whether this was the last line in flight.
    public mutating func end() -> Bool {
        pending = max(0, pending - 1)
        return pending == 0
    }
}
