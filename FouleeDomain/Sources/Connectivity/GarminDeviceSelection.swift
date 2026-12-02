import Foundation

/// When the phone takes Garmin Connect's answer to « Choisir ma montre », and
/// how much of it (#778). The answer comes back through a URL scheme any app or
/// web page can open, so it is only taken shortly after the user asked for it,
/// and only within bounds no real selection exceeds.
nonisolated public enum GarminDeviceSelection {
    /// How long after « Choisir ma montre » an answer is taken: enough to pick
    /// a watch in Garmin Connect, not enough to stay open for a forged URL.
    public static let answerWindow: TimeInterval = 15 * 60

    /// More watches than one person pairs with Garmin Connect.
    public static let maximumDevices = 8

    /// Longer than any name Garmin Connect gives a watch.
    public static let maximumNameLength = 64

    /// Whether an answer arriving at `now` follows a request made at
    /// `requestedAt`. Without a request, or with one that expired or lies in
    /// the future, it is refused.
    public static func acceptsAnswer(requestedAt: Date?, now: Date) -> Bool {
        guard let requestedAt else { return false }
        let elapsed = now.timeIntervalSince(requestedAt)
        return elapsed >= 0 && elapsed <= answerWindow
    }

    /// `name`, cut to the longest a watch can have.
    public static func boundedName(_ name: String) -> String {
        String(name.prefix(maximumNameLength))
    }
}
