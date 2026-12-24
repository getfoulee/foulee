import Foundation

/// Whether the widgets and the Live Activity hide their figures while the
/// iPhone is locked (#717): Réglages › Affichage › « Masquer les chiffres ».
///
/// Kept in the app group, the one store the widget process reads, and never
/// in iCloud: a Lock Screen is this iPhone's. The Live Activity extension has
/// no app group, so the app copies the switch into the activity's attributes
/// when it starts one.
///
/// Off unless turned on: an install that never touched it shows its figures
/// as every build before it did.
nonisolated public enum LockScreenPrivacy {
    static let key = "lockScreen.hidesFigures"

    /// The app group, as the widgets and the app read it; the screenshot
    /// capture's throwaway suite on a capture run (`SharedStore`).
    public static var appGroup: UserDefaults? { UserDefaults(suiteName: SharedStore.activeSuiteName) }

    public static func hidesFigures(in defaults: UserDefaults?) -> Bool {
        defaults?.bool(forKey: key) ?? false
    }

    public static func write(_ hidesFigures: Bool, to defaults: UserDefaults?) {
        defaults?.set(hidesFigures, forKey: key)
    }
}
