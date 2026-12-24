import Dependencies
import FouleeDesignSystem
import SwiftUI

/// The outing's control row (#1419, maquettes « Course » and « Vélo »):
/// « Pause » or « Reprendre » in Soleil on the left, « Arrêter » held on the
/// right, apart from it. The phone's own outing and one followed from a watch
/// share it (#1306), so a brushed tap ends neither.
struct LiveSessionControls: View {
    /// What the left of the row offers.
    enum PauseControl: Equatable {
        /// « Pause » or « Reprendre », as last confirmed; `isWaiting` while a
        /// watch has not answered the last tap.
        case toggle(isPaused: Bool, isWaiting: Bool = false)
        /// A Garmin takes no pause from the phone: say where it is done.
        case onGarmin
        /// Nothing yet: a watch whose first figures have not arrived.
        case none
    }

    var pause: PauseControl
    /// Ends the session; `false` when the end did not go through, and
    /// « Arrêter » answers again.
    var onStop: () async -> Bool
    var onTogglePause: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            pauseColumn
                .frame(maxWidth: .infinity)
            // Held about a second, so a brushed tap ends nothing (#1211).
            HoldToStopButton(action: onStop)
                .frame(maxWidth: .infinity)
        }
        .padding(.horizontal, 20)
    }

    @ViewBuilder
    private var pauseColumn: some View {
        switch pause {
        case .toggle(let isPaused, let isWaiting):
            pauseButton(isPaused: isPaused)
                .disabled(isWaiting)
        case .onGarmin:
            Text("Mets ta séance en pause depuis ta Garmin.")
                .font(FouleeFont.footnote)
                .foregroundStyle(FouleeColor.secondaryText)
                .multilineTextAlignment(.center)
                .frame(minHeight: RoundActionButton.Size.large.side)
        case .none:
            Color.clear.frame(height: RoundActionButton.Size.large.side)
        }
    }

    /// Told apart by their word and their glyph, not their colour: both in
    /// Soleil, « Pause » under two bars, « Reprendre » under a triangle.
    private func pauseButton(isPaused: Bool) -> some View {
        let icon = isPaused ? FouleeIcon.play : FouleeIcon.pause
        let label: LocalizedStringResource = isPaused ? "Reprendre" : "Pause"
        return RoundActionButton(label: label, systemImage: icon, role: .pause, size: .large, showsCaption: true, action: onTogglePause)
            // Capped like a tab bar's labels, with the system's large content
            // viewer past it: « Reprendre » pushed the controls off screen.
            .cappedTextSize()
            .accessibilityShowsLargeContentViewer {
                Label { Text(label) } icon: { Image(systemName: icon) }
            }
    }
}

/// « Arrêter » held about a second (#1211): a ring fills around the dark disc,
/// and a quick tap ends nothing. VoiceOver keeps a direct action. Its label
/// says it at rest, « Maintiens pour arrêter », and a quick tap answers with
/// a light tap and a word (#1311). A full hold ends the session once (#1419).
struct HoldToStopButton: View {
    var action: () async -> Bool

    @Dependency(\.date) private var date
    @Environment(\.isEnabled) private var isEnabled

    @State private var hold = StopHold()
    @State private var progress: CGFloat = 0
    /// Counts the quick taps: each one vibrates and shows the hint again.
    @State private var quickTaps = 0
    @State private var showsHint = false

    private let size = RoundActionButton.Size.large

    var body: some View {
        VStack(spacing: 8) {
            ZStack {
                RoundActionCircle(systemImage: FouleeIcon.stop, role: .stop, size: size)
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(FouleeColor.action, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .padding(2)
            }
            .frame(width: size.side, height: size.side)
            .contentShape(Circle())
            .onLongPressGesture(
                minimumDuration: StopHold.duration,
                maximumDistance: StopHold.slideTolerance,
                perform: finish,
                onPressingChanged: pressingChanged
            )
            .sensoryFeedback(.impact(weight: .light), trigger: hold.isHolding)
            .sensoryFeedback(.impact(weight: .light), trigger: quickTaps)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Arrêter")
            .accessibilityHint("Maintiens appuyé pour arrêter")
            // Said once the end is asked: a watch may take a moment to close.
            .accessibilityValue(hold.phase == .ended ? Text("Arrêt en cours…") : Text(verbatim: ""))
            .accessibilityAddTraits(.isButton)
            .accessibilityAction(.default, finish)
            Text(label)
                .font(FouleeFont.headline)
                .foregroundStyle(FouleeColor.ink)
                .multilineTextAlignment(.center)
                .cappedTextSize()
                .accessibilityHidden(true)
        }
        .opacity(isEnabled ? 1 : 0.4)
        .task(id: quickTaps) {
            guard quickTaps > 0 else { return }
            showsHint = true
            try? await Task.sleep(for: .seconds(2))
            showsHint = false
        }
    }

    private var label: LocalizedStringResource {
        if hold.phase == .ended { return "Arrêt en cours…" }
        if hold.isHolding { return "Maintiens" }
        return showsHint ? "Maintiens 1 seconde" : "Maintiens pour arrêter"
    }

    private func pressingChanged(_ pressing: Bool) {
        if pressing {
            hold.press(at: date.now)
        } else if hold.release(at: date.now) {
            // Lifted before the ring filled: nothing ended, say how.
            quickTaps += 1
        }
        let fills = pressing && hold.isHolding
        withAnimation(fills ? .linear(duration: StopHold.duration) : .easeOut(duration: 0.2)) {
            progress = fills ? 1 : 0
        }
    }

    /// The ring full, or VoiceOver's action: the end is asked once, and asked
    /// again only if it did not go through.
    private func finish() {
        progress = 0
        guard hold.complete() else { return }
        Task {
            if await !action() { hold.rearm() }
        }
    }
}
