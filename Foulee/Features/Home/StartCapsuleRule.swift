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
