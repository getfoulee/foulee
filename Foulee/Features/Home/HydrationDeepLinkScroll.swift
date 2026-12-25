import SwiftUI

/// Scrolls the home to the hydration card when a hydration link fires (widget
/// tap, getfoulee.app/hydratation). Handles both orders: URL before the content is
/// mounted (cold launch → `onAppear`) and after (warm open → `onChange`).
struct HydrationDeepLinkScroll: ViewModifier {
    let proxy: ScrollViewProxy
    @Binding var pending: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .onAppear(perform: scrollIfPending)
            .onChange(of: pending) { _, _ in scrollIfPending() }
    }

    private func scrollIfPending() {
        guard pending else { return }
        pending = false
        // Slight delay so the freshly mounted scroll content has laid out.
        // No stored handle: a repeat deep link just scrolls to the same card,
        // so a stale fire is harmless and cancellation would be dead weight.
        Task {
            try? await Task.sleep(for: .seconds(0.3))
            withAnimation(reduceMotion ? nil : .default) { proxy.scrollTo("hydrationCard", anchor: .center) }
        }
    }
}
