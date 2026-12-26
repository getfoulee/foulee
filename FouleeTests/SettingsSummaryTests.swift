import FouleeDomain
import Foundation
import Testing
@testable import Foulee

@Suite("SettingsSummary")
struct SettingsSummaryTests {
    /// #1315: the Planning row joined this one.
    @Test("Goals read the active days, minutes and steps")
    func goals() {
        #expect(SettingsSummary.goals(days: Weekday.workWeek, minutesGoal: 20, stepsGoal: 6_000)
            == "En semaine · 20 min · \(6_000.groupedText()) pas")
        #expect(SettingsSummary.goals(days: Set(Weekday.allCases), minutesGoal: 60, stepsGoal: 10_000)
            == "Tous les jours · 1 h · \(10_000.groupedText()) pas")
    }

    @Test("Usual day sets are named, others counted", arguments: [
        (Set<Weekday>(), "Aucun jour"),
        (Set(Weekday.allCases), "Tous les jours"),
        (Weekday.workWeek, "En semaine"),
        ([.saturday, .sunday], "Le week-end"),
        ([.wednesday], "Le mercredi"),
        ([.monday, .wednesday, .friday], "3 jours")
    ] as [(Set<Weekday>, String)])
    func days(days: Set<Weekday>, expected: String) {
        #expect(SettingsSummary.daysText(days) == expected)
    }

    @Test("Hydration says off, the goal, then the reminder rhythm")
    func hydration() {
        #expect(SettingsSummary.hydration(enabled: false, goalML: 2_000, remindersEnabled: true, intervalMinutes: 120)
            == "Désactivée")
        #expect(SettingsSummary.hydration(enabled: true, goalML: 2_000, remindersEnabled: false, intervalMinutes: 120)
            == "2,0 L")
        #expect(SettingsSummary.hydration(enabled: true, goalML: 2_400, remindersEnabled: true, intervalMinutes: 90)
            == "2,4 L · rappel toutes les 1 h 30")
    }

    @Test("Water reminders say their rhythm and window")
    func hydrationReminders() {
        let text = SettingsSummary.hydrationReminders(
            start: TimeOfDay(hour: 9, minute: 0),
            end: TimeOfDay(hour: 21, minute: 0),
            intervalMinutes: 120
        )
        #expect(text == "Toutes les 2 h, de 09:00 à 21:00.")
    }

    @Test("Notifications count with the right plural", arguments: [
        (0, "Aucun rappel"),
        (1, "1 rappel actif"),
        (3, "3 rappels actifs")
    ] as [(Int, String)])
    func notifications(count: Int, expected: String) {
        #expect(SettingsSummary.notifications(activeCount: count) == expected)
    }

    @Test("Notifications blocked in iOS say so, whatever the toggles")
    func notificationsBlocked() {
        #expect(SettingsSummary.notifications(activeCount: 3, permission: .denied) == "Coupées dans iOS")
        #expect(SettingsSummary.notifications(activeCount: 0, permission: .denied) == "Coupées dans iOS")
    }

    /// #1596: « 3 rappels actifs » promised reminders iOS was never asked to allow.
    @Test("Reminders switched on before the sheet was answered are to allow, not active")
    func notificationsNeverAsked() {
        #expect(SettingsSummary.notifications(activeCount: 3, permission: .notDetermined) == "À autoriser")
        #expect(SettingsSummary.notifications(activeCount: 0, permission: .notDetermined) == "Aucun rappel")
    }

    @Test("Reminders say nothing before the permission is read")
    func notificationsNotReadYet() {
        #expect(SettingsSummary.notifications(activeCount: 3, permission: .unknown).isEmpty)
        #expect(SettingsSummary.notifications(activeCount: 0, permission: .unknown).isEmpty)
    }

    /// #1315: « 2 refusées » sent the user looking for which.
    @Test("Refused permissions are named, and say nothing before they are read")
    func access() {
        #expect(SettingsSummary.access(refused: nil).isEmpty)
        #expect(SettingsSummary.access(refused: []) == "Tout est autorisé")
        #expect(SettingsSummary.access(refused: [.locationDenied]) == "Refusé : Position")
        let both = ["Position", "Mouvements"].formatted(.list(type: .and))
        #expect(SettingsSummary.access(refused: [.locationDenied, .motionDenied]) == "Refusé : \(both)")
    }

    @Test("A permission never asked is to allow, never « tout est autorisé », and a refusal outranks it")
    func unaskedAccess() {
        #expect(SettingsSummary.access(refused: [], unasked: [.motion]) == "À autoriser : Mouvements")
        #expect(SettingsSummary.access(refused: [.waterWriteDenied], unasked: [.location]) == "Refusé : Eau")
    }

    /// #1596: the row said « Tout est autorisé » under « Coupées dans iOS ».
    @Test("Notifications refused or never asked are named like any other permission")
    func notificationsAccess() {
        #expect(SettingsSummary.access(refused: [], notifications: .denied) == "Refusé : Notifications")
        let both = ["Position", "Notifications"].formatted(.list(type: .and))
        #expect(SettingsSummary.access(refused: [.locationDenied], notifications: .denied) == "Refusé : \(both)")
        #expect(SettingsSummary.access(refused: [], unasked: [.notifications], notifications: .notDetermined)
            == "À autoriser : Notifications")
        #expect(SettingsSummary.access(refused: [], notifications: .unknown) == "Tout est autorisé")
    }

    @Test("Ta montre counts routines and gyms, or says what is missing: the watch, or Foulée on it")
    func watch() {
        #expect(SettingsSummary.watch(.noWatch, routineCount: 2, gymCount: 1)
            == "Guide Garmin · le reste avec une Apple Watch")
        #expect(SettingsSummary.watch(.appMissing, routineCount: 2, gymCount: 1) == "Foulée n'est pas sur ta montre")
        #expect(SettingsSummary.watch(.ready, routineCount: 0, gymCount: 0) == "Aucune routine · Aucune salle")
        #expect(SettingsSummary.watch(.ready, routineCount: 1, gymCount: 3) == "1 routine · 3 salles")
    }

    /// #1596: a paired watch without the app was told « Avec une Apple Watch. ».
    @Test("A paired watch without Foulée is not a missing watch")
    func watchAvailability() {
        #expect(WatchAvailability(isPaired: false, isAppInstalled: false) == .noWatch)
        #expect(WatchAvailability(isPaired: true, isAppInstalled: false) == .appMissing)
        #expect(WatchAvailability(isPaired: true, isAppInstalled: true) == .ready)
        #expect(WatchAvailability.ready.missing == nil)
        #expect(WatchAvailability.noWatch.missing != WatchAvailability.appMissing.missing)
    }

    @Test("Affichage says the theme, the shared route, then whether the Lock Screen hides the figures")
    func display() {
        #expect(SettingsSummary.display(theme: .system, route: .fullMap, hidesFiguresWhenLocked: false)
            == "Système · Carte complète")
        #expect(SettingsSummary.display(theme: .dark, route: .hiddenEnds, hidesFiguresWhenLocked: true)
            == "Sombre · Départ et arrivée masqués · chiffres masqués")
    }

    /// Water reminders only fire while hydration tracking is on, so they only
    /// count then — the summary must not promise a reminder that never comes.
    @Test("Water reminders count only while hydration is on")
    func activeReminderCount() {
        let prefs = UserPreferences(defaults: UserDefaults(suiteName: "settings-summary-\(UUID())") ?? .standard)
        prefs.notificationsEnabled = true
        prefs.recapNotificationsEnabled = true
        prefs.sessionNotificationsEnabled = true
        prefs.hydrationRemindersEnabled = true
        prefs.hydrationEnabled = false
        #expect(prefs.activeReminderCount == 3)
        prefs.hydrationEnabled = true
        #expect(prefs.activeReminderCount == 4)
        prefs.notificationsEnabled = false
        prefs.sessionNotificationsEnabled = false
        #expect(prefs.activeReminderCount == 2)
    }
}

/// The time slot stays within reach whatever the reminder (#1731).
@Suite("Time slot choice")
struct TimeSlotChoiceTests {
    @Test("With the reminder off, the slot has a switch of its own that says what it does", arguments: [false, true])
    func slotWithoutReminder(isReminderOn: Bool) throws {
        let preferences = UserPreferences(defaults: UserDefaults(suiteName: "time-slot-\(UUID())") ?? .standard)
        preferences.notificationsEnabled = isReminderOn
        let page = SettingsNotificationsPage(preferences: preferences, store: AccessStore())
        let choice = try #require(ViewTreeProbe.first(TimeSlotChoice.self, in: page.body))

        let toggle = ViewTreeProbe.first(SettingsToggle.self, in: choice.body)
        #expect((toggle == nil) == isReminderOn)
        guard let toggle else { return }
        #expect(String(localized: toggle.title) == "Ton créneau")
        toggle.isOn = true
        #expect(preferences.timeSlotEnabled)
    }
}
