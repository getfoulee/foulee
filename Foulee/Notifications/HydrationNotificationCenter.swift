import Dependencies
import FouleeDomain
@preconcurrency import UserNotifications
import WidgetKit

/// Handles taps on the hydration reminder's actions — and, as the app's one
/// notification delegate, routes a tap on a recap notification (issue #344).
/// iOS launches the app in the background to run the hydration actions, so we
/// read the live prefs and write straight to Health / reschedule — no UI needed. Set as the notification-center delegate
/// once at launch (`FouleeApp.init`).
///
/// Uses the completion-handler delegate methods (not the `async` variants):
/// the async forms proved crash-prone here, and the completion-handler form is
/// the long-stable contract — we just hop the real work onto a `Task`.
///
/// `@unchecked Sendable` because an `NSObject` subclass can never be checked
/// `Sendable` (issue #405); it only holds immutable, `Sendable`
/// references.
/// `nonisolated`: the delegate is called on the notification center's queue.
nonisolated final class HydrationNotificationCenter: NSObject, UNUserNotificationCenterDelegate, @unchecked Sendable {
    static let shared = HydrationNotificationCenter()

    /// Given at init so a test hands its own. The notifications client is a
    /// `@Dependency` read when an action runs (`handle(action:)`): iOS
    /// launches the app in the background straight into this delegate, and
    /// with no test around it the dependency is the live client.
    private let healthWater: HealthWaterClient
    private let defaults: UserDefaults

    init(healthWater: HealthWaterClient = .liveValue, defaults: UserDefaults = .standard) {
        self.healthWater = healthWater
        self.defaults = defaults
        super.init()
    }

    func configure() {
        UNUserNotificationCenter.current().delegate = self
    }

    /// Show hydration banners even when the app is in the foreground.
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound])
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        // A recap notification (issue #344) opens its recap, a session one
        // (#530) the Bilan of its outing. The tap itself brings the app to the
        // foreground; the home presents the sheet.
        let request = response.notification.request
        let recap = RecapNotification.kind(fromIdentifier: request.identifier).map(RecapNotification.request(for:))
            ?? SessionNotification.request(identifier: request.identifier, userInfo: request.content.userInfo)
        if let recap {
            let completion = UncheckedSendableBox(completionHandler)
            Task { @MainActor in
                HomeRouter.shared.open(.recap(recap))
                completion.value()
            }
            return
        }
        let action = response.actionIdentifier
        // The completion handler isn't Sendable; box it so it can cross into
        // the Task. Safe — it's invoked exactly once when the work finishes.
        let completion = UncheckedSendableBox(completionHandler)
        Task {
            await self.handle(action: action)
            // The system's completion synchronously runs UIKit snapshot/state-
            // restoration work on the calling thread, which asserts off-main
            // (SIGABRT in _performBlockAfterCATransactionCommitSynchronizes —
            // crash reports builds 93/95). Always deliver it on the main thread.
            await MainActor.run { completion.value() }
        }
    }

    // iOS wakes the app in the *background* to run this. Read the settings
    // as stored: don't spin up a `@MainActor @Observable` UserPreferences
    // here (heavy + a likely crash source in a background launch).
    func handle(action: String) async {
        switch action {
        case HydrationNotification.drankAction:
            await handleDrank()
        case HydrationNotification.snoozeAction:
            // "Rappelle-moi" → fire a one-off reminder after the snooze delay.
            // Read when the action runs: the live client in the app, with or
            // without a scene, and the one a test put in its place.
            @Dependency(\.notifications) var notifications
            let minutes = PreferencesSnapshot(defaults: defaults).hydrationSnoozeMinutes
            try? await notifications.scheduleHydrationSnooze(TimeInterval(minutes * 60))
            HydrationNotification.confirm(kind: "snooze", amount: minutes)
        default:
            break
        }
    }

    /// "J'ai bu" → log one glass to Health; the reminder is dismissed by the
    /// system automatically. A denied authorization or a failed save stamps a
    /// "failed" confirmation — shown as an error toast on the next open —
    /// instead of pretending the glass counted; the reminder grid only shifts
    /// on success.
    private func handleDrank() async {
        let glassML = PreferencesSnapshot(defaults: defaults).hydrationGlassML
        guard !(await healthWater.waterWriteDenied()) else {
            HydrationNotification.confirm(kind: "failed", amount: glassML)
            return
        }
        let sample: UUID
        do {
            sample = try await healthWater.logWater(glassML)
        } catch {
            HydrationNotification.confirm(kind: "failed", amount: glassML)
            return
        }
        // Refresh the widget snapshot's water so the hydration ring is
        // up to date even though the app UI may never come up.
        if let total = try? await healthWater.todayWaterML() {
            SharedStore.updateWater(intakeML: total)
        }
        // The water only (#787).
        WidgetCenter.shared.reloadTimelines(ofKind: WidgetKind.hydration)
        // Shift today's reminder grid: next one a full interval from now,
        // not 3 minutes later because a fixed slot was coming up.
        let previous = await HydrationReminderScheduler().recordDrinkAndReschedule(defaults: defaults)
        HydrationNotification.confirm(
            kind: "drank",
            amount: glassML,
            undo: HydrationNotification.Undo(sample: sample, milliliters: glassML, previousDrinkAt: previous)
        )
    }
}
