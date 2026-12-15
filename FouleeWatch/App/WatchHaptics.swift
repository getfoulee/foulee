import FouleeDomain
import Foundation
import WatchKit

/// The session's haptics that may fall together — a change of sport, a
/// kilometre — played at least `HapticSpacing.minimumGap` apart (#1177), so
/// both are felt rather than one swallowing the other.
@MainActor
final class WatchHaptics {
    static let shared = WatchHaptics()

    private var lastPlayed: Date?

    func play(_ haptic: WKHapticType) async {
        let wait = HapticSpacing.wait(lastPlayed: lastPlayed, now: .now)
        // Booked before the wait, so a third haptic queues behind this one.
        lastPlayed = Date.now.addingTimeInterval(wait)
        if wait > 0 { try? await Task.sleep(for: .seconds(wait)) }
        WKInterfaceDevice.current().play(haptic)
    }

    /// A confirmed change of sport, felt in its direction.
    func play(_ direction: SportChangeDirection) async {
        await play(direction == .up ? .directionUp : .directionDown)
    }
}
