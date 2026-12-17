import Dependencies
import FouleeDesignSystem
import SwiftUI

/// Réglages (issue #393): a home of summarised rows, each opening the page for
/// one theme. Presented as a sheet from the gear button of the Today screen.
///
/// A stack rather than one long scroll: every value reads at a glance on the
/// home, and changing one is a tap away instead of a hunt through eight cards.
/// Eight rows since #1315; resetting Foulée sits at the foot of À propos.
struct SettingsScreen: View {
    @Bindable var preferences: UserPreferences
    /// Opens Réglages straight on this page, its back button leading home —
    /// the Hydratation sheet's « Régler » lands on the water's page (#1308).
    var opening: SettingsPage?
    var onClose: () -> Void

    @State private var path: [SettingsPage] = []
    @State private var permission = NotificationPermissionStore()
    @State private var access = AccessStore()
    /// Read once when Réglages opens (#917), not on each pass of its body.
    @State private var routines = RoutineStore()
    @State private var gyms = GymStore()
    /// Whether Foulée is on a paired Apple Watch: without one, Ta montre
    /// greys out what only it uses (#1315).
    @State private var hasWatch = false
    @Dependency(\.mirroredWorkout) private var mirroredWorkout
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                FouleeGlassGroup {
                    VStack(spacing: 16) {
                        SheetHeader(eyebrow: "Foulée", title: "Réglages")
                        GlassSection {
                            SettingsPageLink(page: .goals, summary: SettingsSummary.goals(
                                days: preferences.activeDays,
                                minutesGoal: preferences.minutesGoal,
                                stepsGoal: preferences.stepsGoal
                            ))
                            Divider()
                            SettingsPageLink(page: .hydration, summary: SettingsSummary.hydration(
                                enabled: preferences.hydrationEnabled,
                                goalML: preferences.hydrationGoalML,
                                remindersEnabled: preferences.hydrationRemindersEnabled,
                                intervalMinutes: preferences.hydrationIntervalMinutes
                            ))
                            Divider()
                            SettingsPageLink(page: .watch, summary: SettingsSummary.watch(
                                hasWatch: hasWatch,
                                routineCount: routines.routines.count,
                                gymCount: gyms.items.count
                            ))
                        }
                        GlassSection {
                            SettingsPageLink(page: .notifications, summary: SettingsSummary.notifications(
                                activeCount: preferences.activeReminderCount,
                                blockedByIOS: permission.permission == .denied
                            ))
                            Divider()
                            SettingsPageLink(page: .access, summary: SettingsSummary.access(
                                refused: access.refused,
                                unasked: access.unasked
                            ))
                            Divider()
                            SettingsPageLink(page: .privacy, summary: SettingsSummary.privacy(
                                route: preferences.sharedRouteDisplay,
                                hidesFiguresWhenLocked: preferences.hidesFiguresWhenLocked
                            ))
                            Divider()
                            SettingsPageLink(page: .appearance, summary: preferences.themeMode.label)
                        }
                        GlassSection {
                            SettingsPageLink(page: .about, summary: "Version \(AppVersion.current)")
                        }
                    }
                    .screenColumn()
                    .padding(.top, 28)
                    .padding(.bottom, 40)
                }
            }
            .overlay(alignment: .topTrailing) { SheetCloseButton(action: onClose) }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: SettingsPage.self) { page in
                SettingsPageView(
                    page: page,
                    preferences: preferences,
                    permission: permission,
                    access: access,
                    routines: routines,
                    gyms: gyms,
                    hasWatch: hasWatch,
                    onReset: onClose
                )
            }
        }
        .onAppear(perform: openRequestedPage)
        .task { await refresh() }
        // Back from iOS Settings or Santé: show what the user just changed there.
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await refresh() } }
        }
    }

    /// Pushed before the first frame and without the slide: Réglages opens
    /// on the page, it does not travel there.
    private func openRequestedPage() {
        guard let opening, path.isEmpty else { return }
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) { path = [opening] }
    }

    private func refresh() async {
        hasWatch = mirroredWorkout.isWatchAppInstalled()
        async let notifications: Void = permission.refresh()
        async let others: Void = access.refresh()
        _ = await (notifications, others)
    }
}

private struct SettingsPreview: View {
    @State private var preferences = UserPreferences(
        defaults: UserDefaults(suiteName: "preview-settings") ?? .standard
    )
    var body: some View {
        ZStack {
            Wallpaper()
            SettingsScreen(preferences: preferences) {}
        }
    }
}

#Preview("Light") { SettingsPreview().preferredColorScheme(.light) }
#Preview("Dark") { SettingsPreview().preferredColorScheme(.dark) }
