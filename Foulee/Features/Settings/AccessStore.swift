import Dependencies
import FouleeDesignSystem
import FouleeHealth
import FouleeDomain
import Foundation
import Observation

/// The permissions iOS refused Foulée, and those never asked, for the Réglages
/// page that lists them (issues #611, #1082). Read through the clients, so the
/// page never touches CoreLocation, CoreMotion or HealthKit itself.
@Observable
final class AccessStore {
    /// `nil` until read: the home row says nothing rather than « tout est
    /// autorisé » before it knows.
    private(set) var refused: [DegradedState]?
    /// The sheets never answered: not refused, but not granted either (#1082).
    private(set) var unasked: [UnaskedPermission] = []

    @ObservationIgnored @Dependency(\.location) private var location
    @ObservationIgnored @Dependency(\.motionActivity) private var motion
    @ObservationIgnored @Dependency(\.healthWater) private var healthWater

    func refresh() async {
        async let location = location.access()
        async let waterWriteDenied = healthWater.waterWriteDenied()
        let (locationAccess, motionAccess) = (await location, motion.access())
        unasked = UnaskedPermission.allCases.filter {
            switch $0 {
            case .motion: motionAccess == .notDetermined
            case .location: locationAccess == .notDetermined
            }
        }
        refused = DegradedState.permissions(
            location: locationAccess,
            motion: motionAccess,
            waterWriteDenied: await waterWriteDenied
        )
    }

    /// Raises the system sheet, then reads every permission again.
    func ask(_ permission: UnaskedPermission) async {
        switch permission {
        case .motion: _ = await motion.requestAccess()
        case .location: _ = await location.requestWhenInUse()
        }
        await refresh()
    }
}

/// A permission whose system sheet was never answered.
enum UnaskedPermission: CaseIterable {
    case motion, location

    /// Its name, for the Réglages home (#1315).
    var name: String {
        switch self {
        case .motion: String(localized: "Mouvements")
        case .location: String(localized: "Localisation")
        }
    }

    /// What Foulée does with it, said before the sheet asks.
    var reason: LocalizedStringResource {
        switch self {
        case .motion: "Mouvements et forme compte tes pas pendant une séance."
        case .location: "La position trace tes sorties et donne la météo."
        }
    }

    var icon: String {
        switch self {
        case .motion: FouleeIcon.footsteps
        case .location: FouleeIcon.location
        }
    }
}
