import Dependencies
import FouleeDesignSystem
import SwiftUI

/// Links the Foulée watch app to the iPhone (ADR 0009): the Connect IQ SDK
/// only talks to devices the user picked in Garmin Connect. Garmin Connect
/// answers through the `foulee-ciq://` URL, handled by `FouleeApp`.
struct GarminWatchLinkCard: View {
    @Dependency(\.garminConnectIQ) private var garminConnectIQ

    @State private var devices: [GarminDevice] = []
    /// Garmin Connect's answers that linked a watch, each one felt (#1341).
    @State private var links = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Relier l'app Foulée de la montre")
                .font(FouleeFont.headline)
                .betaMarked()
            Text("""
                Pour suivre une séance de la montre sur l'iPhone, noter « J'ai bu » depuis la montre \
                et y voir tes jours d'affilée, choisis ta montre dans Garmin Connect.
                """)
                .font(FouleeFont.footnote)
                .foregroundStyle(FouleeColor.secondaryText)
            if !devices.isEmpty {
                Label(devices.map(\.friendlyName).formatted(.list(type: .and).locale(.app)), systemImage: FouleeIcon.done)
                    .font(FouleeFont.footnote.weight(.semibold))
                    .foregroundStyle(FouleeColor.success)
            }
            PrimaryButton(
                title: devices.isEmpty ? "Choisir ma montre" : "Changer de montre",
                systemIcon: FouleeIcon.watch,
                action: garminConnectIQ.presentDeviceSelection
            )
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .fouleeGlass()
        .onAppear(perform: refresh)
        // After `FouleeApp` stored the answer: a task runs once every handler
        // of this URL has.
        .onOpenURL { _ in Task { refreshAfterSelection() } }
        .sensoryFeedback(FouleeHaptic.success, trigger: links)
    }

    private func refreshAfterSelection() {
        refresh()
        if !devices.isEmpty { links += 1 }
    }

    private func refresh() {
        devices = garminConnectIQ.knownDevices()
    }
}

#Preview { GarminWatchLinkCard().padding() }
