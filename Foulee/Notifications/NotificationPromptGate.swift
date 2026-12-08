import Foundation

/// When Foulée may first ask to send notifications (#757): once a session
/// exists, never during the onboarding or at the first launch. A reminder
/// asked for before the person has moved once is a prompt they cannot judge.
///
/// Opened by the first session recorded on the iPhone, or the first one found
/// in Santé from a watch or another app. It only holds back the requests the
/// reminder schedulers make on their own: « Activer » in Réglages asks
/// whenever it is tapped.
nonisolated enum NotificationPromptGate {
    /// Not under `preferences.`: it describes this device, not a choice to
    /// carry to another one through iCloud.
    static let key = "permissions.notificationsAfterFirstSession"

    static func isOpen(_ defaults: UserDefaults = .standard) -> Bool {
        defaults.bool(forKey: key)
    }

    static func open(_ defaults: UserDefaults = .standard) {
        defaults.set(true, forKey: key)
    }
}
