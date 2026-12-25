import SwiftUI

/// Whether the home's start capsule shows (#1210): once the hero's button
/// has scrolled away, and never because of the bounce at the end of the page.
///
/// On a short home the button passes out of view only while the page is
/// pulled past its end: the capsule came, the page sprang back, and it left
/// (#1662). What the button reports during the bounce is kept, and counts
/// once the page is back within its bounds.
nonisolated struct StartCapsuleRule: Equatable {
    private var reportedVisible = true
    private var isPastEnd = false
    /// The hero's button as the capsule sees it: on screen until it has left
    /// a page at rest or scrolling within its bounds.
    private(set) var isHeroVisible = true

    /// The hero's button came into view, or left it.
    mutating func heroChanged(visible: Bool) {
        reportedVisible = visible
        if !isPastEnd { isHeroVisible = visible }
    }

    /// The page is pulled past its end, or back within its bounds.
    mutating func pageChanged(pastEnd: Bool) {
        isPastEnd = pastEnd
        if !pastEnd { isHeroVisible = reportedVisible }
    }
}

extension View {
    /// Tells when a scroll view is pulled past the end of its page, and when
    /// it is back within its bounds.
    func onScrollPastEnd(_ action: @escaping (Bool) -> Void) -> some View {
        onScrollGeometryChange(for: Bool.self) { page in
            page.contentOffset.y > page.contentSize.height + page.contentInsets.bottom - page.containerSize.height + 1
        } action: { _, pastEnd in
            action(pastEnd)
        }
    }
}
