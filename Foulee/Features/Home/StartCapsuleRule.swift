import SwiftUI

/// Whether the home's start capsule shows (#1210): once the page has come to
/// rest with the hero's button scrolled away.
///
/// The button leaving the screen is not enough. On a short home it leaves
/// only while the page is pulled past its end, and comes back when the page
/// springs back: the capsule came and went with the bounce (#1547, #1662).
/// Telling the bounce from the page's geometry was right on one iPhone and
/// wrong on another, where the capsule never came. So the capsule waits for
/// the scroll to stop: what the button reports while the page moves counts
/// where the page rests. A button that comes back hides the capsule at once,
/// so the two never offer the start together.
nonisolated struct StartCapsuleRule: Equatable {
    /// The name of the page's coordinate space: the scroll view's content,
    /// where the hero's button is measured.
    static let page = "today.page"

    /// Whether a button that starts at `top` in the page has begun to leave:
    /// the page, `scrolled` points from its start, has taken the button's top
    /// under the status bar. Measured on the owner's iPhone (#1662): at the
    /// end of his page the button's last points still showed under the top
    /// of the screen, out of reach, and waiting for the whole button to pass
    /// never brought the capsule. A button not laid out yet is not away.
    static func isAway(top: CGFloat?, scrolled: CGFloat) -> Bool {
        guard let top else { return false }
        return scrolled > top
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
    /// it has scrolled past the top of a button that starts at `heroTop` in
    /// the page.
    func startCapsule(_ rule: Binding<StartCapsuleRule>, heroTop: CGFloat?) -> some View {
        onScrollPhaseChange { _, phase in
            rule.wrappedValue.pageChanged(atRest: phase == .idle)
        }
        .onScrollGeometryChange(for: Bool.self) { page in
            StartCapsuleRule.isAway(top: heroTop, scrolled: page.contentOffset.y + page.contentInsets.top)
        } action: { _, away in
            rule.wrappedValue.heroChanged(visible: !away)
        }
    }
}
