// Same as `ActiveSessionStore`: `Activity` predates Sendable annotations, and
// this type only ever touches it from the main actor.
@preconcurrency import ActivityKit
import FouleeDomain
import FouleeLiveActivityModel
import Foundation

/// The outing's Live Activity, told one thing at a time (#784).
///
/// Every update and the end go down one stream, drained by one task: they
/// reach ActivityKit in the order they were told, so a figure counted before a
/// pause can never land after it. The stream keeps only the newest message —
/// the last thing told is the truth, and an update not yet sent when a newer
/// one comes is no longer worth sending.
///
/// The figures that move all the time are retold at most once per `interval`;
/// a change of phase goes at once, still in turn. Figures that do not move
/// are retold every `keepAlive`, before the Lock Screen marks them stale.
final class SessionLiveActivity {
    /// Shortest time between two retellings of the figures.
    static let interval: TimeInterval = 10
    /// How long after it was last told a running outing draws itself stale
    /// on the Lock Screen: the app has then stopped telling it.
    static let staleAfter: TimeInterval = 10 * 60
    /// How long figures that do not move go untold: half of `staleAfter`, so
    /// one retelling missed still leaves the outing fresh.
    static let keepAlive: TimeInterval = staleAfter / 2

    /// When an activity last told at `sentAt` is to be retold.
    static func pacer(sentAt: Date) -> UpdatePacer {
        UpdatePacer(interval: interval, keepAlive: keepAlive, sentAt: sentAt)
    }

    private enum Message: Sendable {
        case update(ActivityContent<SessionActivityState>)
        case end(ActivityContent<SessionActivityState>?)
    }

    private let continuation: AsyncStream<Message>.Continuation
    private let delivery: Task<Void, Never>
    private var pacer: UpdatePacer

    /// `startedAt`: when `activity` was requested with its first content.
    init(_ activity: Activity<SessionActivityAttributes>, startedAt: Date) {
        let (messages, continuation) = AsyncStream.makeStream(of: Message.self, bufferingPolicy: .bufferingNewest(1))
        self.continuation = continuation
        pacer = Self.pacer(sentAt: startedAt)
        delivery = Task {
            for await message in messages {
                switch message {
                case .update(let content):
                    await activity.update(content)
                case .end(let content):
                    await activity.end(content, dismissalPolicy: .immediate)
                }
            }
        }
    }

    /// A change of phase: told now, after whatever was told before it.
    func tell(_ content: ActivityContent<SessionActivityState>, at now: Date) {
        pacer.markSent(at: now)
        continuation.yield(.update(content))
    }

    /// The figures moved; they go at the next `tellIfDue` that falls due.
    func noteChange() {
        pacer.noteChange()
    }

    /// Retell the figures if they moved and `interval` has passed, or if
    /// they did not and `keepAlive` has. `content` is only built when they go.
    func tellIfDue(at now: Date, _ content: () -> ActivityContent<SessionActivityState>) {
        guard pacer.takeDue(at: now) else { return }
        continuation.yield(.update(content()))
    }

    /// End the activity once what was told before has gone; nothing told
    /// after this is sent.
    func end(with content: ActivityContent<SessionActivityState>?) async {
        continuation.yield(.end(content))
        continuation.finish()
        await delivery.value
    }
}
