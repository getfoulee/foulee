import Foundation

/// How a confirmed change of sport feels on the wrist (#1177): up into a run,
/// down into a walk. The same glow on the screen both ways; only the haptic
/// says which way.
nonisolated public enum SportChangeDirection: Equatable, Sendable {
    case up
    case down
}

nonisolated public extension SessionActivity {
    /// The direction of a change from `old` to this sport, `nil` for no change
    /// or a pair other than walking and running.
    func changeDirection(from old: SessionActivity) -> SportChangeDirection? {
        guard old != self else { return nil }
        switch (old, self) {
        case (.walking, .running): return .up
        case (.running, .walking): return .down
        default: return nil
        }
    }
}

/// Two haptics close together blur into one (#1177): the second waits until
/// `minimumGap` has passed since the first, so a change of sport and a
/// kilometre crossed at the same moment are both felt.
nonisolated public enum HapticSpacing {
    public static let minimumGap: TimeInterval = 1.5

    /// How long the next haptic waits, given when the last one played.
    public static func wait(lastPlayed: Date?, now: Date) -> TimeInterval {
        guard let lastPlayed else { return 0 }
        return max(0, minimumGap - now.timeIntervalSince(lastPlayed))
    }
}

/// A change of sport said aloud and to VoiceOver (#1323): the new sport's
/// name, once it has held for `settle`. A change undone within that second is
/// never said, so a hesitant detection does not stutter « Course, Marche ».
nonisolated public enum SportChangeAnnouncement {
    public static let settle: Duration = .seconds(1)

    /// What to say now that `current` has held for `settle`: its name, or
    /// `nil` when it is the sport last said.
    public static func text(current: SessionActivity, lastSaid: SessionActivity) -> String? {
        current == lastSaid ? nil : current.label
    }
}
