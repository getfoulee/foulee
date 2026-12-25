import SwiftUI

/// Whether the home's start capsule shows (#1210): once the page has come to
/// rest with the hero's button out of the thumb's reach, at the top of the
/// screen or beyond it.
///
/// The capsule waits for the scroll to stop. At the top of a page pulled
/// past its start, or during any bounce, what the button's place says while
/// the page moves counts where the page rests: the capsule used to come and
/// go with the bounce (#1547, #1662). A button that comes back within reach
/// hides the capsule at once.
nonisolated struct StartCapsuleRule: Equatable {
    /// The name of the page's coordinate space: the scroll view's content,
    /// where the hero's button is measured.
    static let page = "today.page"

    /// Whether a button that starts at `top` in the page has left the place
    /// where the thumb finds it: the page, `scrolled` points from its start,
    /// has taken the button's top into the upper third of the `visible`
    /// height.
    ///
    /// Measured on the owner's iPhone (#1662): his page is 1 086 points long
    /// in 778 visible, so it scrolls 308 points and the button, which starts
    /// at 411, never leaves the screen. It ends up under the goal card, 103
    /// points from the top, where nobody looks for it once the page is at
    /// its end; waiting for it to leave the screen never brought the
    /// capsule. A button not laid out yet is not away.
    static func isAway(top: CGFloat?, scrolled: CGFloat, visible: CGFloat) -> Bool {
        guard let top else { return false }
        return top - scrolled < visible / 3
    }

    private var reportedVisible = true
    private var isAtRest = true
    /// The hero's button as the capsule sees it.
    private(set) var isHeroVisible = true

    /// The hero's button came into view, or left it.
    mutating func heroChanged(visible: Bool) {
        reportedVisible = visible
        if visible || isAtRest { isHeroVisible = visible }
    }

    /// The page started to move, or came to rest.
    mutating func pageChanged(atRest: Bool) {
        isAtRest = atRest
        if atRest { isHeroVisible = reportedVisible }
    }
}

extension View {
    /// On the home's scroll view: tells `rule` when the page stops, and when
    /// it has taken a button that starts at `heroTop` in the page out of the
    /// thumb's reach.
    func startCapsule(_ rule: Binding<StartCapsuleRule>, heroTop: CGFloat?) -> some View {
        onScrollPhaseChange { _, phase in
            rule.wrappedValue.pageChanged(atRest: phase == .idle)
        }
        .onScrollGeometryChange(for: Bool.self) { page in
            StartCapsuleRule.isAway(
                top: heroTop,
                scrolled: page.contentOffset.y + page.contentInsets.top,
                visible: page.containerSize.height
            )
        } action: { _, away in
            rule.wrappedValue.heroChanged(visible: !away)
        }
    }
}
