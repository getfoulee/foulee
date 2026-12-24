import Dependencies
import FouleeDesignSystem
import FouleeHealth
import FouleeDomain
import Foundation
import Observation

/// The permissions iOS refused Foulée, and those never asked (issues #611,
/// #1082): the one source for the Réglages home, Autorisations and
/// Notifications, so no two rows tell a different state. Read through the
/// clients, so a page never touches CoreLocation, CoreMotion, HealthKit or
/// `UNUserNotificationCenter` itself.
@Observable
final class AccessStore {
    /// `nil` until read: the home row says nothing rather than « tout est
    /// autorisé » before it knows.
    private(set) var refused: [DegradedState]?
    /// The sheets never answered: not refused, but not granted either (#1082).
    private(set) var unasked: [UnaskedPermission] = []
    /// `.unknown` until read: draws nothing rather than a banner that
    /// flickers away.
    private(set) var notifications = NotificationPermission.unknown

    @ObservationIgnored @Dependency(\.location) private var location
    @ObservationIgnored @Dependency(\.motionActivity) private var motion
    @ObservationIgnored @Dependency(\.healthWater) private var healthWater
    @ObservationIgnored @Dependency(\.notifications) private var notificationsClient

    func refresh() async {
        async let location = location.access()
        async let waterWriteDenied = healthWater.waterWriteDenied()
        async let notificationStatus = notificationsClient.authorizationStatus()
        let (locationAccess, motionAccess) = (await location, motion.access())
        let notifications = NotificationPermission(await notificationStatus)
        unasked = UnaskedPermission.allCases.filter {
            switch $0 {
            case .motion: motionAccess == .notDetermined
            case .location: locationAccess == .notDetermined
            case .notifications: notifications == .notDetermined
            }
        }
        self.notifications = notifications
        refused = DegradedState.permissions(
            location: locationAccess,
            motion: motionAccess,
            waterWriteDenied: await waterWriteDenied
        )
    }

    /// Raises the system sheet, then reads every permission again. iOS shows
    /// each sheet once: after a refusal only its Settings give it back.
    func ask(_ permission: UnaskedPermission) async {
        switch permission {
        case .motion: _ = await motion.requestAccess()
        case .location: _ = await location.requestWhenInUse()
        case .notifications: _ = try? await notificationsClient.requestAuthorization()
        }
        await refresh()
    }
}

/// A permission whose system sheet was never answered.
enum UnaskedPermission: CaseIterable {
    case motion, location, notifications

    /// Its name, for the Réglages home (#1315).
    var name: String {
        switch self {
        case .motion: String(localized: "Mouvements")
        case .location: String(localized: "Position")
        case .notifications: String(localized: "Notifications")
        }
    }

    /// What Foulée does with it, said before the sheet asks.
    var reason: LocalizedStringResource {
        switch self {
        case .motion: "Mouvements et forme compte tes pas pendant une séance."
        case .location: "La position trace tes sorties et donne la météo."
        case .notifications: "Foulée n'a pas encore la permission de t'envoyer des rappels."
        }
    }

    var icon: String {
        switch self {
        case .motion: FouleeIcon.footsteps
        case .location: FouleeIcon.location
        case .notifications: FouleeIcon.notificationsOff
        }
    }
}
