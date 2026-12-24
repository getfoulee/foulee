import SwiftUI

/// The wrist's outing, presented over the home (issue #279).
///
/// In a modifier of its own because `TodayScreen` is at SwiftLint's file limit,
/// and because these two behaviours are one idea: the phone shows the outing it
/// did not start, and steps aside for it if it had started one.
extension View {
    func mirroredWalkCover(
        store: MirroredSessionStore,
        isPresented: Binding<Bool>,
        isWalking: Bool,
        scheme: ColorScheme,
        handOver: @escaping () -> Void
    ) -> some View {
        fullScreenCover(isPresented: isPresented) {
            MirroredSessionScreen(store: store, onDismiss: { isPresented.wrappedValue = false })
                .preferredColorScheme(scheme)
        }
        // A mirror arriving during a phone walk: the watch wins, once the
        // phone's outing is stopped and saved (#1552). `handOver` does that and
        // closes the walk's screen; the mirror rises when that screen is gone.
        .onChange(of: store.isMirroring) { _, mirroring in
            guard mirroring else {
                // The wrist finished — by « Arrêter » held here (issue
                // #282) or on the watch itself. Either way the screen has
                // nothing left to show, and it closes on the *outcome* rather
                // than on the tap: `stop()` still has to fold and save, and can
                // fail. Dismissing on the tap would claim a result the phone
                // cannot know.
                isPresented.wrappedValue = false
                return
            }
            // A start asked from here (#911): straight to the session, as
            // the phone's own start would.
            if store.takeWatchStart() {
                isPresented.wrappedValue = true
                return
            }
            guard isWalking else { return }
            handOver()
        }
    }
}
