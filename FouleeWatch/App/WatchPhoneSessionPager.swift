import FouleeDesignSystem
import FouleeDomain
import MapKit
import SwiftUI

/// The phone's session on the wrist (issue #342): the figures, the controls
/// and the route, paged like a watch session.
///
/// The figures page **is** the watch session's own page, fed from the phone:
/// one way to read a session, whichever device records it. The phone has no
/// heart-rate sensor, so its tile shows a dash.
///
/// The same order as the wrist's own session (ADR 0008): the controls to the
/// left of the figures, which are the page it opens on.
struct WatchPhoneSessionPager: View {
    let snapshot: SessionSnapshot
    var isSending: Bool
    var errorMessage: String?
    var onCommand: (PhoneSessionCommand) -> Void
    /// « Masquer », offered once the phone has gone quiet (#1008).
    var onHide: (() -> Void)?

    // Opens on the figures, with the controls one swipe to the left.
    // periphery:ignore - read only through `$page`, like the route page's
    // camera: Periphery 3.8 does not count a macro `@State`'s projected value
    // as a use (issue #404).
    @State private var page: WatchSessionPage = .session

    var body: some View {
        let metrics = snapshot.metrics
        TabView(selection: $page) {
            WatchPhoneSessionControlsPage(
                snapshot: snapshot,
                metrics: metrics,
                isSending: isSending,
                errorMessage: errorMessage,
                onCommand: onCommand,
                onHide: onHide
            )
            .tag(WatchSessionPage.controls)
            WatchSessionMetricsPage(metrics: metrics, errorMessage: errorMessage)
                .tag(WatchSessionPage.session)
            WatchPhoneSessionRoutePage(portions: snapshot.routePortions)
                .tag(WatchSessionPage.route)
        }
        .tabViewStyle(.page)
    }
}

/// Pause, resume and stop the phone's session — next to the figures, so
/// ending it is never more than one gesture away (issue #274's rule).
///
/// The buttons ask; the screen changes when the phone says the session did.
private struct WatchPhoneSessionControlsPage: View {
    let snapshot: SessionSnapshot
    let metrics: WatchWorkoutMetrics
    var isSending: Bool
    /// The command's failure, under the buttons that sent it (#1332).
    var errorMessage: String?
    var onCommand: (PhoneSessionCommand) -> Void
    var onHide: (() -> Void)?

    private var isPaused: Bool { snapshot.phase == .paused }

    var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                Label("Séance de l'iPhone", systemImage: FouleeIcon.phone)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                WatchSessionClock(metrics: metrics, size: 22)
                    .foregroundStyle(.secondary)

                HStack(alignment: .top, spacing: 16) {
                    WatchControlButton(
                        title: "Terminer",
                        systemImage: FouleeIcon.close,
                        tint: FouleeColor.stop,
                        role: .destructive,
                        action: { onCommand(.stop) }
                    )
                    WatchControlButton(
                        title: isPaused ? "Reprendre" : "Pause",
                        systemImage: isPaused ? FouleeIcon.play : FouleeIcon.pause,
                        tint: isPaused ? FouleeColor.resume : FouleeColor.pausing,
                        action: { onCommand(isPaused ? .resume : .pause) }
                    )
                }

                // Where the tap was (#1332): the iPhone takes a moment to
                // answer, and may not answer at all.
                if isSending {
                    ProgressView()
                        .accessibilityLabel("Envoi à l'iPhone")
                } else if let errorMessage {
                    Label(errorMessage, systemImage: FouleeIcon.warning)
                        .font(.caption2)
                        .foregroundStyle(FouleeColor.attention)
                        .multilineTextAlignment(.center)
                }

                // How old the figures are, rather than a pretence of live (ADR 0003, D2).
                Text("Relevé il y a \(snapshot.sentAt, style: .relative)")
                    .font(.caption2)
                    .foregroundStyle(.secondary)

                // The phone no longer answers: the wrist need not wait for it.
                if let onHide {
                    Button("Masquer", action: onHide)
                        .accessibilityHint("Revient à l'accueil de ta montre")
                }
            }
            .disabled(isSending)
            .padding(.horizontal, 6)
            .padding(.top, 8)
        }
        .sessionPage("Contrôles")
    }
}

/// The phone's route, framed to fit as it grows. Zoom only, like the watch's
/// own « Plan » page: a map that pans would swallow the pager's swipe.
private struct WatchPhoneSessionRoutePage: View {
    let portions: [WatchRoutePortion]

    @State private var position: MapCameraPosition = .automatic

    var body: some View {
        Group {
            if WatchRouteLine.isDrawable(portions) {
                Map(position: $position, interactionModes: .zoom) {
                    WatchRouteLine(portions: portions)
                }
                .mapStyle(.standard(pointsOfInterest: .excludingAll))
                .onAppear { position = WatchRouteLine.camera(fitting: portions) }
                .onChange(of: portions.map(\.coordinates.count)) {
                    position = WatchRouteLine.camera(fitting: portions)
                }
            } else {
                VStack(spacing: 6) {
                    Image(systemName: FouleeIcon.locationOutline)
                        .font(.title2)
                        .foregroundStyle(.tint)
                    Text("Tracé en attente")
                        .font(.headline)
                    Text("Le parcours de l'iPhone apparaîtra dès ses premiers points GPS.")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
            }
        }
        .sessionPage("Plan du parcours")
    }
}
