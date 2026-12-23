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

    /// « 2,0 L · rappel toutes les 2 h », « 2,0 L », or « Désactivée ».
    static func hydration(enabled: Bool, goalML: Int, remindersEnabled: Bool, intervalMinutes: Int) -> String {
        guard enabled else { return String(localized: "Désactivée") }
        let goal = "\(litres(goalML)) L"
        return remindersEnabled
            ? String(localized: "\(goal) · rappel toutes les \(durationText(minutes: intervalMinutes))")
            : goal
    }

    /// « Toutes les 2 h, de 09:00 à 21:00 ».
    static func hydrationReminders(start: TimeOfDay, end: TimeOfDay, intervalMinutes: Int) -> String {
        String(localized: "Toutes les \(durationText(minutes: intervalMinutes)), de \(start.clockText) à \(end.clockText).")
    }

    /// « Aucun rappel », « 1 rappel actif », « 3 rappels actifs » — or
    /// « Coupées dans iOS » when no reminder can arrive whatever the toggles
    /// say (#394).
    static func notifications(activeCount: Int, blockedByIOS: Bool = false) -> String {
        if blockedByIOS { return String(localized: "Coupées dans iOS") }
        return activeCount > 0 ? String(localized: "\(activeCount) rappels actifs") : String(localized: "Aucun rappel")
    }

    /// `nil` before the permissions are read: an empty line rather than a
    /// guess (issue #611). A sheet never answered is not a grant (#1082).
    /// Named rather than counted (#1315): « 2 refusées » sent the user
    /// looking for which.
    static func access(refused: [DegradedState]?, unasked: [UnaskedPermission] = []) -> String {
        guard let refused else { return "" }
        if !refused.isEmpty {
            return String(localized: "Refusé : \(refused.map(\.permissionName).formatted(.list(type: .and).locale(.app)))")
        }
        if !unasked.isEmpty {
            return String(localized: "À autoriser : \(unasked.map(\.name).formatted(.list(type: .and).locale(.app)))")
        }
        return String(localized: "Tout est autorisé")
    }

    /// The watch's settings at a glance (#1315), or what the page holds
    /// without an Apple Watch: the Garmin guide.
    static func watch(hasWatch: Bool, routineCount: Int, gymCount: Int) -> String {
        guard hasWatch else { return String(localized: "Guide Garmin · le reste avec une Apple Watch") }
        let routines = routineCount > 0 ? String(localized: "\(routineCount) routines") : String(localized: "Aucune routine")
        let gyms = gymCount > 0 ? String(localized: "\(gymCount) salles") : String(localized: "Aucune salle")
        return "\(routines) · \(gyms)"
    }

    /// « Carte complète », or « Carte complète · chiffres masqués » when the
    /// Lock Screen hides them (#1315).
    static func privacy(route: SharedRouteDisplay, hidesFiguresWhenLocked: Bool) -> String {
        hidesFiguresWhenLocked
            ? String(localized: "\(route.label) · chiffres masqués")
            : route.label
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
            notificationsEnabled,
            recapNotificationsEnabled,
            sessionNotificationsEnabled,
            hydrationEnabled && hydrationRemindersEnabled
        ]
            .filter { $0 }
            .count
    }
}
