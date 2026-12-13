import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// Autorisations (issue #611): every permission iOS refused, each with what
/// Foulée cannot do without it and the button that gives it back, then those
/// never asked, each with the button that asks (#1082).
struct SettingsAccessPage: View {
    let store: AccessStore

    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(spacing: 16) {
            if let refused = store.refused {
                if refused.isEmpty, store.unasked.isEmpty {
                    GlassSection {
                        Label {
                            Text("Foulée a tout ce qu'il lui faut.").font(FouleeFont.callout)
                        } icon: {
                            Image(systemName: FouleeIcon.check).foregroundStyle(FouleeColor.success)
                        }
                    }
                }
                ForEach(refused, id: \.self) { DegradedBanner(state: $0) }
                ForEach(store.unasked, id: \.self) { permission in
                    SettingsBanner(message: permission.reason, icon: permission.icon, action: "Autoriser") {
                        Task { await store.ask(permission) }
                    }
                }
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
