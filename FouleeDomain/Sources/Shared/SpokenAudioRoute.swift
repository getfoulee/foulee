import Foundation

/// Which output the watch tries for an announcement (#1286).
///
/// watchOS sends an app's sound to the watch's speaker unless its audio
/// session asks for the long-form route, the one the music plays on: the
/// AirPods when they are connected, the speaker otherwise on the watches that
/// allow it. A watch that cannot play long-form audio on its speaker shows a
/// route picker instead when no headphones are there, and an announcement each
/// kilometre must not open it each kilometre: once that route is refused, the
/// announcements stay on the speaker for `retryDelay`, then try again, in case
/// the earphones have been connected meanwhile.
nonisolated public struct SpokenAudioRoute: Sendable, Equatable {
    public enum Output: Sendable, Equatable {
        /// The long-form route, shared with the music.
        case shared
        /// The watch's own speaker.
        case speaker
    }

    /// How long a refused long-form route is left alone.
    public static let retryDelay: TimeInterval = 15 * 60

    private var refusedAt: Date?

    public init() {}

    /// The output to try for an announcement said at `now`.
    public func output(at now: Date) -> Output {
        guard let refusedAt, now.timeIntervalSince(refusedAt) < Self.retryDelay else { return .shared }
        return .speaker
    }

    /// The long-form route could not be activated at `now`.
    public mutating func refused(at now: Date) {
        refusedAt = now
    }

    /// The long-form route was activated.
    public mutating func accepted() {
        refusedAt = nil
    }
}
