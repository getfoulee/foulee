import Dependencies
import FouleeDomain
import Foundation
import Observation

/// The challenges of Ta montre (#756, #1316): the ones waiting on the watch, and
/// scheduling another.
@Observable
final class ChallengeStore {
    private(set) var upcoming: [ScheduledChallenge] = []
    /// Scheduling was refused, in iOS's Réglages: the sheet says where.
    private(set) var isDenied = false

    @ObservationIgnored @Dependency(\.workoutScheduler) private var scheduler
    @ObservationIgnored @Dependency(\.date) private var date

    /// Whether a paired watch lets this iPhone schedule at all.
    var isSupported: Bool { scheduler.isSupported() }

    /// The challenges still to come, soonest first.
    func load() async {
        let now = date.now
        upcoming = await scheduler.scheduled()
            .filter { $0.date > now }
            .sorted { $0.date < $1.date }
    }

    /// Schedule `challenge`, asking for the permission the first time.
    /// - Returns: whether it was scheduled.
    @discardableResult
    func schedule(_ challenge: StreakChallenge, calendar: Calendar = .current) async -> Bool {
        guard challenge.isSchedulable(at: date.now) else { return false }
        guard await scheduler.requestAuthorization() else {
            isDenied = true
            return false
        }
        isDenied = false
        await scheduler.schedule(challenge.plan, challenge.dateComponents(calendar: calendar))
        await load()
        return true
    }

    func remove(_ challenge: ScheduledChallenge) async {
        await scheduler.remove(challenge)
        await load()
    }
}
