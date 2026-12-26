import FouleeDesignSystem
import SwiftUI

extension View {
    /// Over a sheet of the home: « Ferme cet écran pour démarrer ta séance »
    /// while a shortcut's start waits under it. The start is dropped after
    /// `HomeRouter.startMaxAge`, and the notice with it. At the bottom, and
    /// never taking a tap: the sheet's « × » stays in reach under no notice.
    func shortcutWaitingNotice(router: HomeRouter) -> some View {
        overlay(alignment: .bottom) { ShortcutWaitingNotice(router: router).allowsHitTesting(false) }
    }
}

private struct ShortcutWaitingNotice: View {
    let router: HomeRouter

    var body: some View {
        ZStack(alignment: .bottom) {
            if router.waitingShortcut != nil {
                Label("Ferme cet écran pour démarrer ta séance", systemImage: FouleeIcon.play)
                    .toastCapsule(tint: FouleeColor.attention)
                    .padding(.bottom, 12)
                    .motionTransition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.spring(duration: 0.35), value: router.waitingShortcut)
        .task(id: router.waitingShortcut) {
            guard router.waitingShortcut != nil else { return }
            // The notice is not where VoiceOver's focus is: said aloud.
            AccessibilityNotification.Announcement(String(localized: "Ferme cet écran pour démarrer ta séance")).post()
            // A little past the limit, so the start reads as expired.
            try? await Task.sleep(for: .seconds(HomeRouter.startMaxAge + 0.5))
            guard !Task.isCancelled else { return }
            router.dropExpiredStart()
        }
    }
}
