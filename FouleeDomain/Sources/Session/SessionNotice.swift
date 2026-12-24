import Foundation

/// A notification to send for an outing that just landed (issue #529): what
/// the register decided, told by its highlight.
nonisolated public struct SessionNotice: Equatable, Sendable {
    public static let prefix = "foulee.session."

    /// Stable while the outing grows: a later notice for the same outing
    /// replaces the pending one.
    public var identifier: String
    public var fireAt: Date
    public var title: String
    public var body: String
    /// The outing announced, to open it on a tap.
    public var startedAt: Date
    public var endedAt: Date

    public init(identifier: String, fireAt: Date, title: String, body: String, startedAt: Date, endedAt: Date) {
        self.identifier = identifier
        self.fireAt = fireAt
        self.title = title
        self.body = body
        self.startedAt = startedAt
        self.endedAt = endedAt
    }
}

nonisolated public extension SessionAnnouncements {
    /// The notices `workouts` call for at `now`, the register updated.
    ///
    /// Each one is measured against the same `workouts` it was found in, and
    /// avoids the angle of the outing announced before it. A session the
    /// watch sent sets or efforts for is told by them (#906): `details` are
    /// every one the iPhone keeps.
    ///
    /// `hidesFigures` is « Masquer les chiffres » (#717): a notification
    /// lands on the Lock Screen like a widget, so it then names the session
    /// and leaves its distance, duration and records in the app.
    mutating func notices(
        for workouts: [WorkoutSummary],
        details: [SessionDetail] = [],
        hidesFigures: Bool = false,
        now: Date,
        calendar: Calendar = .iso8601Monday
    ) -> [SessionNotice] {
        announce(workouts, now: now).map { announcement in
            let own = SessionDetails.details(of: announcement.outing.outingLegs, in: details)
            let benchmark = SessionBenchmark.make(for: announcement.outing, among: workouts, calendar: calendar)
            let highlight = SessionHighlight.content(of: announcement.outing, details: own, among: details)
                ?? SessionHighlight.pick(for: benchmark, avoiding: angle(before: announcement.id))
            record(highlight.angle, for: announcement.id)
            return SessionNotice(
                identifier: SessionNotice.prefix + announcement.id.uuidString,
                fireAt: announcement.fireAt,
                title: hidesFigures ? announcement.outing.activity.recordedTitle() : highlight.title,
                body: hidesFigures ? kitText("Le détail t'attend dans Foulée.") : highlight.body,
                startedAt: announcement.outing.startedAt,
                endedAt: announcement.outing.endedAt
            )
        }
    }
}
