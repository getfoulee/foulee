import Combine
import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// Floating confirmation of a glass — « Verre noté : +250 ml » — logged in the
/// app or from a notification action, or of a snooze, « Rappel dans 15 min ».
/// Without it, nothing tells the user their tap counted and they log a second
/// glass by hand. A "failed" stamp (denied authorization or failed save in the
/// background action) surfaces as an error toast for the same reason. Consumes
/// the stamp the action handler wrote whenever the scene comes alive (or
/// immediately, via `actionHandled`, if already visible).
///
/// A logged glass comes with « Annuler » (issue #354), kept on screen longer
/// so there is time to reach it, and longer still under VoiceOver, which is
/// told every toast. On the home and in the Hydratation
/// sheet alike (#1308): only the one on top listens, so the confirmation is
/// never shown under the sheet.
struct HydrationActionToast: View {
    /// `false` while another toast is on top: the stamp is left for it.
    var isActive = true
    /// Called when a logged glass was confirmed — lets the home re-read Health
    /// so the hydration card reflects the new intake right away.
    var onLogged: () -> Void = {}
    /// Takes a glass back; `false` when Santé refused.
    var onUndo: (HydrationNotification.Undo) async -> Bool = { _ in false }

    @Environment(\.scenePhase) private var scenePhase
    @State private var message: String?
    @State private var isError = false
    @State private var undo: HydrationNotification.Undo?
    /// Where a failed glass is fixed (#1449): « Ouvrir Santé » in the toast.
    @State private var remedy: DegradedState.Remedy?
    @Environment(\.openURL) private var openURL
    @State private var hideTask: Task<Void, Never>?

    /// Stamps older than this are stale (app reopened long after the tap).
    private static let maxStampAge: TimeInterval = 25

    /// How long a toast stays: one with a button long enough to read it and
    /// reach the button, with VoiceOver long enough to hear it and find it.
    private static func visibleSeconds(hasAction: Bool) -> Double {
        guard hasAction else { return 2.8 }
        return UIAccessibility.isVoiceOverRunning ? 20 : 8
    }

    var body: some View {
        ZStack(alignment: .top) {
            if let message {
                HStack(spacing: 12) {
                    Label(message, systemImage: isError ? FouleeIcon.warning : FouleeIcon.done)
                    if let undo {
                        Button { take(back: undo) } label: { Text("Annuler").toastAction() }
                            .buttonStyle(.pressable)
                            .accessibilityLabel("Annuler ce verre")
                    }
                    if let remedy {
                        Button { openURL(remedy.url) } label: { Text(verbatim: remedy.title).toastAction() }
                            .buttonStyle(.pressable)
                    }
                }
                .toastCapsule(tint: tint)
            }
        }
        .sensoryFeedback(isError ? .error : .success, trigger: message)
        .onAppear(perform: consumeStamp)
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { consumeStamp() }
        }
        .onReceive(NotificationCenter.default.publisher(for: HydrationNotification.actionHandled)) { _ in
            consumeStamp()
        }
    }

    private func consumeStamp() {
        guard isActive else { return }
        let defaults = UserDefaults.standard
        guard let stamp = defaults.dictionary(forKey: HydrationNotification.confirmKey),
              let at = stamp["at"] as? TimeInterval,
              let kind = stamp["kind"] as? String else { return }
        defaults.removeObject(forKey: HydrationNotification.confirmKey)
        guard Date().timeIntervalSince1970 - at < Self.maxStampAge else { return }

        let amount = stamp["amount"] as? Int ?? 0
        switch kind {
        case "drank":
            onLogged()
            show(WaterLogOutcome.logged(milliliters: amount).dialog, undo: HydrationNotification.Undo(stamp: stamp))
        case "failed":
            // The closed list's words and remedy (#1449), as on the home card.
            let failure = FailureNotice(.logWater, cause: .other)
            show(failure.problem, asError: true, remedy: failure.remedy)
        default:
            show(String(localized: "Rappel dans \(amount) min"))
        }
    }

    private var tint: Color {
        isError ? FouleeColor.attention : FouleeColor.water
    }

    /// Delete the glass, then say how it went in the same toast.
    private func take(back glass: HydrationNotification.Undo) {
        undo = nil
        hideTask?.cancel()
        Task {
            if await onUndo(glass) {
                show(String(localized: "Verre annulé : −\(servingText(millilitres: glass.milliliters))"))
            } else {
                show(String(localized: "Impossible d'annuler ce verre — vérifie Santé"), asError: true)
            }
        }
    }

    private func show(
        _ text: String,
        asError: Bool = false,
        undo: HydrationNotification.Undo? = nil,
        remedy: DegradedState.Remedy? = nil
    ) {
        isError = asError
        withAnimation(.spring(duration: 0.35)) {
            message = text
            self.undo = undo
            self.remedy = remedy
        }
        // The toast is not where VoiceOver's focus is: said aloud.
        AccessibilityNotification.Announcement(text).post()
        // Cancellable so a rapid second toast isn't hidden by the first's timer.
        hideTask?.cancel()
        hideTask = Task {
            try? await Task.sleep(for: .seconds(Self.visibleSeconds(hasAction: undo != nil || remedy != nil)))
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.3)) {
                message = nil
                self.undo = nil
                self.remedy = nil
            }
        }
    }
}

extension View {
    /// A toast's capsule at the top of a screen: the hydration's and the
    /// home's reminder put off.
    func toastCapsule(tint: Color) -> some View {
        font(FouleeFont.footnote.weight(.semibold))
            .foregroundStyle(FouleeColor.onSignal)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(tint, in: Capsule())
            .shadow(color: tint.opacity(0.35), radius: 12, x: 0, y: 6)
            .padding(.top, 6)
            .motionTransition(.move(edge: .top).combined(with: .opacity))
    }
}

private extension View {
    /// The label of a button inside the toast. A ring rather than a lighter
    /// fill: its word stays on the toast's own colour, at the contrast
    /// `onSignal` is checked for (#1460). The ring is about 24 pt high; the
    /// touch area is 44 pt, the toast's own height around it.
    func toastAction() -> some View {
        font(FouleeFont.footnote.weight(.bold))
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .overlay(Capsule().strokeBorder(FouleeColor.onSignal.opacity(0.6), lineWidth: 1))
            .touchTarget(drawn: 24)
    }
}
