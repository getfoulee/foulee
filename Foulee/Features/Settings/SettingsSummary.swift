import FouleeDomain
import Foundation

/// The one-line values the Réglages home prints under each row (issue #393),
/// so a setting can be read without opening its page. Pure functions of plain
/// values: the wording is pinned by tests, not by screenshots.
enum SettingsSummary {
    /// « En semaine · 20 min · 6 000 pas »: the days the streak follows, then
    /// how much a day — the Planning row joined this one in #1315.
    static func goals(days: Set<Weekday>, minutesGoal: Int, stepsGoal: Int) -> String {
        String(localized: "\(daysText(days)) · \(durationText(minutes: minutesGoal)) · \(stepsGoal.groupedText()) pas")
    }

    /// The active days in words, the usual sets by name.
    static func daysText(_ days: Set<Weekday>) -> String {
        switch days {
        case []: String(localized: "Aucun jour")
        case Set(Weekday.allCases): String(localized: "Tous les jours")
        case Weekday.workWeek: String(localized: "En semaine")
        case [.saturday, .sunday]: String(localized: "Le week-end")
        default:
            if days.count == 1, let day = days.first {
                String(localized: "Le \(day.fullName)")
            } else {
                String(localized: "\(days.count) jours")
            }
        }
    }

    /// « 2,0 L · rappel toutes les 2 h », « 2,0 L », or « Désactivée »;
    /// « 68 fl oz » where the region counts in fluid ounces.
    static func hydration(enabled: Bool, goalML: Int, remindersEnabled: Bool, intervalMinutes: Int) -> String {
        guard enabled else { return String(localized: "Désactivée") }
        let goal = volumeText(millilitres: goalML)
        return remindersEnabled
            ? String(localized: "\(goal) · rappel toutes les \(durationText(minutes: intervalMinutes))")
            : goal
    }

    /// « Toutes les 2 h, de 09:00 à 21:00 ».
    static func hydrationReminders(start: TimeOfDay, end: TimeOfDay, intervalMinutes: Int) -> String {
        String(localized: "Toutes les \(durationText(minutes: intervalMinutes)), de \(start.clockText) à \(end.clockText).")
    }

    /// « Aucun rappel », « 1 rappel actif », « 3 rappels actifs », or what
    /// keeps them from arriving whatever the toggles say: « Coupées dans
    /// iOS » (#394), « À autoriser » while the sheet was never answered. An
    /// empty line until the permission is read, as for `access`.
    static func notifications(activeCount: Int, permission: NotificationPermission = .allowed) -> String {
        guard permission != .unknown else { return "" }
        guard activeCount > 0 else {
            return permission == .denied ? String(localized: "Coupées dans iOS") : String(localized: "Aucun rappel")
        }
        return switch permission {
        case .denied: String(localized: "Coupées dans iOS")
        case .notDetermined: String(localized: "À autoriser")
        case .unknown: ""
        case .allowed: String(localized: "\(activeCount) rappels actifs")
        }
    }

    /// `nil` before the permissions are read: an empty line rather than a
    /// guess (issue #611). A sheet never answered is not a grant (#1082).
    /// Named rather than counted (#1315): « 2 refusées » sent the user
    /// looking for which. Notifications count like the others, so this row
    /// never says « Tout est autorisé » under « Coupées dans iOS ».
    static func access(
        refused: [DegradedState]?,
        unasked: [UnaskedPermission] = [],
        notifications: NotificationPermission = .allowed
    ) -> String {
        guard let refused else { return "" }
        let refusedNames = refused.map(\.permissionName)
            + (notifications == .denied ? [UnaskedPermission.notifications.name] : [])
        if !refusedNames.isEmpty {
            return String(localized: "Refusé : \(refusedNames.formatted(.list(type: .and).locale(.app)))")
        }
        if !unasked.isEmpty {
            return String(localized: "À autoriser : \(unasked.map(\.name).formatted(.list(type: .and).locale(.app)))")
        }
        return String(localized: "Tout est autorisé")
    }

    /// The watch's settings at a glance (#1315), or what is missing to have
    /// them: Foulée on the paired watch, or the watch itself, when the page
    /// holds only the Garmin guide.
    static func watch(_ watch: WatchAvailability, routineCount: Int, gymCount: Int) -> String {
        switch watch {
        case .noWatch: return String(localized: "Guide Garmin · le reste avec une Apple Watch")
        case .appMissing: return String(localized: "Foulée n'est pas sur ta montre")
        case .ready: break
        }
        let routines = routineCount > 0 ? String(localized: "\(routineCount) routines") : String(localized: "Aucune routine")
        let gyms = gymCount > 0 ? String(localized: "\(gymCount) salles") : String(localized: "Aucune salle")
        return "\(routines) · \(gyms)"
    }

    /// « Système · Carte complète », with « · chiffres masqués » when the
    /// Lock Screen hides them (#1315).
    static func display(theme: ThemeMode, route: SharedRouteDisplay, hidesFiguresWhenLocked: Bool) -> String {
        let shown = hidesFiguresWhenLocked
            ? String(localized: "\(route.label) · chiffres masqués")
            : route.label
        return "\(theme.label) · \(shown)"
    }
}

extension DegradedState {
    /// The permission a refusal is about, for the Réglages home (#1315).
    var permissionName: String {
        switch self {
        case .locationDenied: String(localized: "Position")
        case .motionDenied: String(localized: "Mouvements")
        case .waterWriteDenied: String(localized: "Eau")
        case .healthUnreadable, .weatherUnavailable, .noData, .historyLimited: title
        }
    }
}

extension UserPreferences {
    /// Reminders that will actually be scheduled: water ones only count while
    /// hydration tracking itself is on, as `HydrationReminderScheduler` does.
    var activeReminderCount: Int {
        [
            self.notificationsEnabled,
            self.recapNotificationsEnabled,
            self.sessionNotificationsEnabled,
            self.hydrationEnabled && self.hydrationRemindersEnabled
        ]
            .filter { $0 }
            .count
    }
}
