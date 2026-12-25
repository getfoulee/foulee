import Dependencies
import FouleeDomain
import Foundation
import UserNotifications

/// The sets of reminders the app keeps pending, each replaced whole.
nonisolated enum ReminderSet: Hashable, Sendable {
    case outing
    case hydration
    case recap
}

/// What a set of reminders is made from (#1585): the same inputs give the
/// same pending requests, so a set is replaced only when they changed. Each
/// set fills its own fields.
nonisolated struct ReminderInputs: Equatable, Sendable {
    // periphery:ignore - read by the comparison alone: a new permission
    // makes the inputs new.
    /// A permission granted in Réglages or in iOS Settings changes no
    /// preference, yet the requests refused before it must go in (#394).
    var authorization: UNAuthorizationStatus
    var outing: [OutingReminder] = []
    var hydration = HydrationReminderPlan()
    // periphery:ignore - read by the comparison alone: a new day makes the
    // inputs new.
    /// The day the hydration plan was made on: its requests are dated from
    /// it, so the same plan another day is other requests.
    var day: Date?
    var recaps: [RecapPeriod.Kind] = []
}

/// Every replacement of pending reminders, one at a time: the sync at each
/// return to the foreground, the grid shifted after a glass (from the app, a
/// notification's button or a Santé wake) and the evening reminder a wake
/// moves.
typealias ReminderQueue = SerialReplacements<ReminderSet, ReminderInputs>

nonisolated private enum ReminderQueueKey: DependencyKey {
    static let liveValue = ReminderQueue()
    static var previewValue: ReminderQueue { ReminderQueue() }
    static var testValue: ReminderQueue { ReminderQueue() }
}

nonisolated extension DependencyValues {
    var reminderQueue: ReminderQueue {
        get { self[ReminderQueueKey.self] }
        set { self[ReminderQueueKey.self] = newValue }
    }
}
