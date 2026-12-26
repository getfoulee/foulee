import SwiftUI

extension View {
    /// Draws the sheet or the full screen `router` holds, and tells it when
    /// one has appeared and when one is gone: without either, what waits in
    /// line never opens, or opens over the one leaving. `onClosed` receives
    /// what has just gone, once the router has opened the next.
    func homePresentations(
        of router: HomeRouter,
        onClosed: @escaping (HomePresentation?) -> Void,
        @ViewBuilder cover: @escaping (HomeCover) -> some View,
        @ViewBuilder sheet: @escaping (HomeSheet) -> some View
    ) -> some View {
        @Bindable var router = router
        return fullScreenCover(item: $router.shownCover, onDismiss: { onClosed(router.dismissed()) }, content: { item in
            cover(item).onAppear { router.appeared() }
        })
        .sheet(item: $router.shownSheet, onDismiss: { onClosed(router.dismissed()) }, content: { item in
            sheet(item).onAppear { router.appeared() }
        })
    }
}
