import Dependencies
import FouleeDomain
import Foundation

/// Sends the notification of an outing that just landed (issue #529): a
/// watch's, Garmin's, another app's — any outing this iPhone did not record
/// itself.
///
/// Runs on every Health wake for a workout and on every outing the Garmin
/// watch sends, from the background as often as not. The register
/// (`SessionAnnouncements`) decides; this reads Santé, keeps the register in
/// the defaults and hands the notices to iOS.
nonisolated struct SessionNotifier {
    /// `UserPreferences`' key, read straight from the defaults like the
    /// hydration observer's: a background wake has no preferences object.
    static let enabledKey = "preferences.sessionNotificationsEnabled"
    private static let registerKey = "sessionNotifications.register"
    /// Six calendar months back, for the comparisons, and a few days to spare.
    static let daysBack = 190

    @Dependency(\.healthWorkouts) private var healthWorkouts
    @Dependency(\.notifications) private var notifications

    /// Announce what landed since the last call. Turned off, the register
    /// still follows, so turning it back on announces nothing from before.
    /// `appGroup` holds « Masquer les chiffres », which a notice follows.
    func outingsChanged(
        now: Date = .now,
        defaults: UserDefaults = .standard,
        appGroup: UserDefaults? = LockScreenPrivacy.appGroup
    ) async {
        // A refused read (locked phone) keeps the register as it was: the
        // next wake reads the same outings.
        guard let recent = await read(HistoryPatch.days) else { return }
        // Only an outing of the last hours is announced: the last two days
        // tell whether there is one, and the months it is compared with are
        // read only then (#1585).
        var workouts = recent
        if Self.update(defaults, now: now, { $0.hasNews(in: recent, now: now) }) {
            guard let all = await read(Self.daysBack) else { return }
            workouts = all
        }
        // A first session from a watch or another app: the next foreground
        // may ask for notifications (#757).
        if !workouts.isEmpty { NotificationPromptGate.open(defaults) }
        let details = SessionDetailStore.all()
        let hidesFigures = LockScreenPrivacy.hidesFigures(in: appGroup)
        let notices = Self.update(defaults, now: now) {
            $0.notices(for: workouts, details: details, hidesFigures: hidesFigures, now: now)
        }
        guard Self.isEnabled(defaults) else { return }
        for notice in notices {
            // Denied or failed: nothing to tell anyone, the outing is in the
            // app regardless.
            await FouleeLog.session.fallback("annonce de sortie") { try await notifications.scheduleSessionNotice(notice) }
        }
    }

    private func read(_ daysBack: Int) async -> [WorkoutSummary]? {
        await FouleeLog.session.fallback("lecture des sorties pour les annonces") {
            try await healthWorkouts.recentWorkouts(daysBack)
        }
    }

    /// An outing recorded on this iPhone: its end screen says it all.
    static func recordedHere(from start: Date, to end: Date, defaults: UserDefaults = .standard) {
        NotificationPromptGate.open(defaults)
        update(defaults, now: start) { $0.markAnnounced(from: start, to: end) }
    }

    /// Opens the register at the first launch with this feature, so the
    /// outings recorded before it are never announced.
    static func prepare(now: Date = .now, defaults: UserDefaults = .standard) {
        update(defaults, now: now) { _ in }
    }

    static func isEnabled(_ defaults: UserDefaults) -> Bool {
        (defaults.object(forKey: enabledKey) as? Bool) ?? true
    }

    /// Several workouts of one Garmin sync wake the observer at once: the
    /// read-modify-write of the register goes one at a time, or two wakes
    /// would each announce the same outing under its own identifier.
    private static let lock = NSLock()

    @discardableResult
    private static func update<Result>(
        _ defaults: UserDefaults,
        now: Date,
        _ change: (inout SessionAnnouncements) -> Result
    ) -> Result {
        lock.withLock {
            var register = defaults.decoded(SessionAnnouncements.self, forKey: registerKey)
                ?? SessionAnnouncements(since: now)
            let result = change(&register)
            defaults.setEncoded(register, forKey: registerKey)
            return result
        }
    }
}

/// What `ActiveSessionStore` tells the notifier, injectable so its tests leave
/// the defaults alone.
nonisolated struct SessionNotificationsClient: Sendable {
    var recordedHere: @Sendable (_ start: Date, _ end: Date) -> Void
}

nonisolated extension SessionNotificationsClient: DependencyKey {
    static let liveValue = SessionNotificationsClient { SessionNotifier.recordedHere(from: $0, to: $1) }
    static let previewValue = SessionNotificationsClient { _, _ in }
    static let testValue = previewValue
}

nonisolated extension DependencyValues {
    var sessionNotifications: SessionNotificationsClient {
        get { self[SessionNotificationsClient.self] }
        set { self[SessionNotificationsClient.self] = newValue }
    }
}
