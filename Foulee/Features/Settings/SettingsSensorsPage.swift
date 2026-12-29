import Dependencies
import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// Capteurs (#1222, #1223): what an outing recorded by the iPhone alone can
/// read. A heart-rate strap is paired in iOS, which reads it by itself: the
/// page only says so. A foot pod is chosen here.
struct SettingsSensorsPage: View {
    @State private var sensor = RunningSensorStore.read()
    /// `nil` until « Chercher un capteur ».
    @State private var search: RunningSensorClient.Search?
    @State private var isSearching = false
    @Dependency(\.runningSensor) private var client
    @Environment(\.openURL) private var openURL

    var body: some View {
        GlassSection("Fréquence cardiaque") {
            Text("""
            Jumelle ta ceinture, ton brassard ou tes écouteurs dans Réglages iOS › Bluetooth. \
            Pendant une sortie enregistrée par ton iPhone, Foulée affiche ce qu'ils mesurent.
            """)
            .font(FouleeFont.callout)
        }
        GlassSection(
            "Capteur de foulée",
            footer: "Son allure remplace celle de ton iPhone, avec ta cadence et ta puissance s'il les mesure."
        ) {
            if let sensor {
                AdaptiveStack(stacked: VStackLayout(alignment: .leading, spacing: 10), regular: HStackLayout(spacing: 12)) {
                    Label(sensor.name, systemImage: FouleeIcon.footsteps)
                        .font(FouleeFont.headline)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Button { choose(nil) } label: {
                        ActionPillLabel(title: "Oublier", style: .secondary, size: .compact)
                    }
                    .buttonStyle(.pressable)
                }
            } else {
                searchContent
            }
        }
        // Bluetooth is let go when the page is left.
        .task(id: isSearching) {
            guard isSearching else { return }
            for await answer in client.search() { search = answer }
        }
    }

    @ViewBuilder private var searchContent: some View {
        if !isSearching {
            SecondaryButton(title: "Chercher un capteur", systemIcon: nil) { isSearching = true }
        } else {
            switch search {
            case .found(let sensors) where !sensors.isEmpty:
                ForEach(sensors) { found in
                    Button { choose(found) } label: {
                        SettingsRow(
                            icon: FouleeIcon.footsteps,
                            tint: ActivityPalette.run,
                            title: .verbatim(found.name),
                            summary: String(localized: "Utiliser ce capteur")
                        )
                    }
                    .buttonStyle(.pressable)
                }
            case .refused:
                SettingsBanner(
                    message: "Le Bluetooth est refusé à Foulée : elle ne peut pas trouver ton capteur.",
                    icon: FouleeIcon.warning,
                    action: "Ouvrir les réglages"
                ) {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }
            case .off:
                Text("Allume le Bluetooth de ton iPhone pour trouver ton capteur.").font(FouleeFont.callout)
            case .found, nil:
                HStack(spacing: 10) {
                    ProgressView()
                    Text("Recherche… Fais quelques pas pour réveiller ton capteur.").font(FouleeFont.callout)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func choose(_ chosen: RunningSensor?) {
        RunningSensorStore.write(chosen)
        sensor = chosen
        isSearching = false
        search = nil
    }
}

#Preview("Capteurs") { SettingsSensorsPage().padding() }
