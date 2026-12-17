import FouleeDomain
import FouleeHealth
@preconcurrency import HealthKit
import Synchronization
@preconcurrency import UserNotifications

/// Handles taps on the hydration reminder's actions when the banner is shown on
/// the **watch** (the phone forwards it there when the wrist is up). Without a
/// delegate *and* the matching category registered on the watch, watchOS just
/// opens the app on a "J'ai bu" tap and the glass is never logged — which is
/// exactly the bug this fixes. Mirrors the phone's `HydrationNotificationCenter`
/// but writes to the watch's own HealthKit (which syncs back to the phone).
/// Set as the delegate once at launch (`FouleeWatchApp.init`).
///
/// `@unchecked Sendable` because an `NSObject` subclass can never be checked
/// `Sendable` (issue #405); its stored properties are an immutable
/// `HKHealthStore` and a `Mutex`.
nonisolated final class WatchHydrationNotificationCenter: NSObject, UNUserNotificationCenterDelegate, @unchecked Sendable {
    static let shared = WatchHydrationNotificationCenter()

    private let store = HKHealthStore()
    /// Whether the wrist is recording an outing, told by `WatchRootView`
    /// (#1327). Read by `willPresent`, which the system calls off the main actor.
    private let outingInProgress = Mutex(false)

    func configure() {
        UNUserNotificationCenter.current().delegate = self
        configureCategory()
    }

    /// Register the phone's own category (#1068), so watchOS can deliver the
    /// tap here instead of only opening the app, with the snooze delay the
    /// iPhone last sent. Again whenever that delay changes.
    func configureCategory() {
        UNUserNotificationCenter.current().setNotificationCategories([
            HydrationNotificationCategory.make(snoozeMinutes: Self.snoozeMinutes)
        ])
    }

    /// The iPhone's delay, 15 minutes until it has sent one.
    private static var snoozeMinutes: Int {
        WatchSyncStore.read()?.hydrationSnoozeMinutes ?? 15
    }

    /// An outing starts or ends: its hydration reminders go silent, or ring again.
    func setOutingInProgress(_ inProgress: Bool) {
        outingInProgress.withLock { $0 = inProgress }
    }

    /// Show the banner if the watch app is already frontmost when it fires.
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler(Self.presentation(
            category: notification.request.content.categoryIdentifier,
            duringOuting: outingInProgress.withLock { $0 }
        ))
    }

    /// A hydration reminder during an outing is a silent banner (#1327): it
    /// stays readable at a glance, without a ring or a tap in the middle of the
    /// effort. Anything else, or the same reminder at rest, rings as before.
    static func presentation(category: String, duringOuting: Bool) -> UNNotificationPresentationOptions {
        guard duringOuting, category == HydrationNotification.category else { return [.banner, .sound] }
        return [.banner]
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let action = response.actionIdentifier
        let completion = UncheckedSendableBox(completionHandler)
        Task {
            await handle(action: action)
            await MainActor.run { completion.value() }
        }
    }

    private func handle(action: String) async {
        switch action {
        case HydrationNotification.drankAction:
            _ = await WatchWaterLog.logGlass(store: store)
        case HydrationNotification.snoozeAction:
            await scheduleSnooze()
        default:
            break
        }
    }

    /// « Rappelle-moi » → a one-off local reminder on the watch after the
    /// iPhone's delay (the phone owns the recurring schedule; this is just the
    /// snooze).
    private func scheduleSnooze() async {
        let center = UNUserNotificationCenter.current()
        guard (try? await center.requestAuthorization(options: [.alert, .sound])) == true else { return }
        let content = UNMutableNotificationContent()
        content.title = HydrationNotification.title
        content.body = HydrationNotification.snoozeBody
        content.categoryIdentifier = HydrationNotification.category
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: TimeInterval(Self.snoozeMinutes * 60), repeats: false)
        let request = UNNotificationRequest(
            identifier: HydrationNotification.snoozePrefix + "watch",
            content: content,
            trigger: trigger
        )
        try? await center.add(request)
    }
}
