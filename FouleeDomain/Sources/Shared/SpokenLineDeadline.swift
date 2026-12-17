/// How long the announcer waits on a line before giving the sound back
/// anyway (#1358): the synthesizer's last buffer and the player's « played
/// back » callback may never come — no voice, no audio output — and a line
/// still waited on keeps the other apps' music paused.
nonisolated public enum SpokenLineDeadline {
    /// The longest a line may take to be rendered.
    public static let rendering: Duration = .seconds(5)

    /// What is left on top of a line's own length for it to be played out.
    public static let margin: Duration = .seconds(2)

    /// The longest `frames` rendered at `sampleRate` may take to be played
    /// out: their length and `margin`.
    public static func playback(frames: Int, sampleRate: Double) -> Duration {
        guard sampleRate > 0, frames > 0 else { return margin }
        return .seconds(Double(frames) / sampleRate) + margin
    }
}
