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

    /// Whether a button that ends at `bottom` in the page has gone past the
    /// top of what the scroll view shows, `scrolled` points from the page's
    /// start. A button not laid out yet is not away.
    static func isAway(bottom: CGFloat?, scrolled: CGFloat) -> Bool {
        guard let bottom else { return false }
        return scrolled > bottom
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
    /// it has scrolled past a button that ends at `heroBottom` in the page.
    func startCapsule(_ rule: Binding<StartCapsuleRule>, heroBottom: CGFloat?) -> some View {
        onScrollPhaseChange { _, phase in
            rule.wrappedValue.pageChanged(atRest: phase == .idle)
        }
        .onScrollGeometryChange(for: Bool.self) { page in
            StartCapsuleRule.isAway(bottom: heroBottom, scrolled: page.contentOffset.y + page.contentInsets.top)
        } action: { _, away in
            rule.wrappedValue.heroChanged(visible: !away)
        }
    }
}
