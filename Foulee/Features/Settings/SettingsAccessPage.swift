import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// Autorisations (issue #611): every permission iOS refused, the
/// notifications among them, each with what Foulée cannot do without it and
/// the button that gives it back, then those never asked, each with the
/// button that asks (#1082).
struct SettingsAccessPage: View {
    let store: AccessStore

    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(spacing: 16) {
            if let refused = store.refused {
                if refused.isEmpty, store.unasked.isEmpty, store.notifications != .denied {
                    GlassSection {
                        Label {
                            Text("Foulée a tout ce qu'il lui faut.").font(FouleeFont.callout)
                        } icon: {
                            Image(systemName: FouleeIcon.check).foregroundStyle(FouleeColor.success)
                        }
                    }
                }
                ForEach(refused, id: \.self) { DegradedBanner(state: $0) }
                if store.notifications == .denied { NotificationsDeniedBanner() }
                ForEach(store.unasked, id: \.self) { UnaskedPermissionBanner(permission: $0, store: store) }
            }
            // Always shown: HealthKit never says a read was refused, so no
            // state above can stand for it.
            SettingsBanner(
                message: "Santé ne dit jamais à Foulée ce que tu partages. Si un chiffre manque, vérifie l'accès de Foulée dans Santé.",
                icon: FouleeIcon.heart,
                action: "Ouvrir Santé"
            ) {
                openURL(AppLinks.health)
            }
        }
    }
}

/// A permission never asked: what Foulée does with it, and the button that
/// raises its sheet. The same on Autorisations and on Notifications.
struct UnaskedPermissionBanner: View {
    let permission: UnaskedPermission
    let store: AccessStore

    var body: some View {
        SettingsBanner(message: permission.reason, icon: permission.icon, action: "Autoriser") {
            Task { await store.ask(permission) }
        }
    }
}

/// Notifications refused: iOS asks once, so the way back is its Settings.
struct NotificationsDeniedBanner: View {
    @Environment(\.openURL) private var openURL

    var body: some View {
        SettingsBanner(
            message: "Les notifications de Foulée sont coupées dans iOS : aucun rappel ne peut arriver.",
            icon: FouleeIcon.notificationsOff,
            action: "Ouvrir les réglages"
        ) {
            if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
        }
    }
}
