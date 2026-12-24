import Combine
import Dependencies
import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// Top-level container. Gates onboarding, shows the home screen once the user
/// has set their goals, and applies the chosen theme to the whole app.
/// Also keeps the walk-reminder schedule in sync with the prefs that
/// drive it (active days + window start + notifications toggle), and the
/// recap notifications with theirs (issue #344).
struct RootView: View {
    @State private var preferences: UserPreferences
    private let whatsNew: WhatsNewStore
    private let cloud: SettingsKeyValueStore?
    @Environment(\.scenePhase) private var scenePhase
    @Dependency(\.healthWorkouts) private var healthWorkouts
    private let scheduler = OutingReminderScheduler()
    private let hydrationScheduler = HydrationReminderScheduler()
    private let recapScheduler = RecapReminderScheduler()

    /// Injectable defaults for the same reason `UserPreferences` takes them:
    /// a test can seed an install — one that finished the pre-#221 flow, say —
    /// in a clean suite and check which branch this view actually renders.
    /// Gating onboarding is the one thing here no test could reach before.
    init(defaults: UserDefaults = .standard, cloud: SettingsKeyValueStore? = nil, appGroup: UserDefaults? = nil) {
        _preferences = State(initialValue: UserPreferences(defaults: defaults, cloud: cloud, appGroup: appGroup))
        whatsNew = WhatsNewStore(defaults: defaults)
        self.cloud = cloud
    }

    var body: some View {
        Group {
            if preferences.hasCompletedOnboarding {
                HomeView()
                    // The first frame a person sees: the wait for real data
                    // starts here (#909), never in a background launch.
                    .onAppear { FluidityMilestones.beginTodayData() }
            } else {
                OnboardingFlow(preferences: preferences) {
                    // The onboarding presents the app: this version's
                    // « Nouveautés » would only repeat it (issue #621).
                    whatsNew.markSeen()
                    preferences.hasCompletedOnboarding = true
                }
            }
        }
        .preferredColorScheme(preferences.themeMode.colorScheme)
        // The redesign's text (#1409): Encre in DM Sans wherever a view sets
        // neither, and the level `.primary` and `.tertiary` are drawn from.
        .foregroundStyle(FouleeColor.ink)
        .font(FouleeFont.body)
        // Réinitialiser, felt (#1341): the one way back to the onboarding.
        .sensoryFeedback(FouleeHaptic.success, trigger: preferences.hasCompletedOnboarding) { done, now in done && !now }
        .environment(preferences)
        .task(id: scheduleKey) { await syncReminders() }
        // The settings and outing merges of the user's other iPhones (issues
        // #616, #617): at launch, then each time iCloud brings a change. The
        // notification comes on a background queue.
        .task { syncWithCloud() }
        .onReceive(
            NotificationCenter.default
                .publisher(for: NSUbiquitousKeyValueStore.didChangeExternallyNotification)
                .receive(on: DispatchQueue.main)
        ) { _ in syncWithCloud() }
        .onReceive(NotificationCenter.default.publisher(for: .watchLastSportReceived)) { _ in
            preferences.reloadLastSport()
        }
        // For the Health observers, which leave the widgets to the home while
        // the app is in front (#1477).
        .onChange(of: scenePhase, initial: true) { _, phase in
            ForegroundPresence.update(isActive: phase == .active)
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .background:
                // Ask for a background refresh so the widgets keep moving
                // while the app stays closed.
                FouleeApp.scheduleAppRefresh()
            case .active:
                // Re-sync every reminder on each foreground. Hydration needs
                // it so the plan made after yesterday's glass, whose hours
                // of the following days are weekly or dated requests,
                // becomes the plain daily grid again; `scheduleKey` alone
                // misses this because it doesn't change on a day boundary.
                // The others need it since #394: permission granted from
                // Réglages, or in iOS Settings, changes no preference either,
                // yet the schedule must follow. A sync whose plan and
                // permission are those of the last one adds no request
                // (`ReminderQueue`).
                Task { await syncReminders() }
                Task { await forgetDeletedWorkouts() }
            default:
                break
            }
        }
    }

    private func syncWithCloud() {
        preferences.syncWithCloud()
        if let cloud { OutingMergeStore.syncWithCloud(cloud) }
        OutingMergeStore.forgetOld()
    }

    /// Reschedule whenever any input that affects the notification schedule
    /// changes (onboarding done + active days + window start + toggle).
    private var scheduleKey: String {
        let days = preferences.activeDays.bitmask
        // Without a slot, the evening reminder's hour moves it instead (#932).
        let start = preferences.timeSlot.map { String($0.lowerBound.rawMinutes) }
            ?? "evening \(preferences.eveningReminderTime.rawMinutes)"
        let on = preferences.notificationsEnabled ? 1 : 0
        let recap = preferences.recapNotificationsEnabled ? 1 : 0
        return "\(preferences.hasCompletedOnboarding):\(days):\(start):\(on):\(recap):\(hydrationKey)"
    }

    /// Hydration inputs that change the reminder schedule.
    private var hydrationKey: String {
        let on = (preferences.hydrationEnabled && preferences.hydrationRemindersEnabled) ? 1 : 0
        let start = preferences.hydrationWindowStart.rawMinutes
        let end = preferences.hydrationWindowEnd.rawMinutes
        let interval = preferences.hydrationIntervalMinutes
        let snooze = preferences.hydrationSnoozeMinutes
        return "\(on):\(start):\(end):\(interval):\(snooze)"
    }

    /// The sets of the sessions deleted from Santé since the last foreground
    /// go with them (#890). A failed read leaves them for the next one.
    private func forgetDeletedWorkouts() async {
        guard preferences.hasCompletedOnboarding else { return }
        try? await WorkoutDeletionStore.forgetDeleted(reading: healthWorkouts.workoutChanges)
    }

    private func syncReminders() async {
        guard preferences.hasCompletedOnboarding else { return }
        // A first session in Santé, from a watch or another app, opens the
        // way to the notification prompt (#757); before it, nothing asks.
        if !NotificationPromptGate.isOpen(preferences.defaults),
           let workouts = try? await healthWorkouts.recentWorkouts(SessionNotifier.daysBack), !workouts.isEmpty {
            NotificationPromptGate.open(preferences.defaults)
        }
        await scheduler.sync(with: preferences)
        await hydrationScheduler.sync(with: preferences)
        await recapScheduler.sync(with: preferences)
    }
}

#Preview {
    RootView()
}
