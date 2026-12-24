import FouleeDomain
import WidgetKit

/// Reload the widgets of `kinds` (`WidgetKind`), and no other: WidgetKit
/// grants a few dozen reloads a day, spent on the widgets whose figures
/// moved (#787). The one place the home, in the foreground, and the Santé
/// wakes, in the background, reload from (#1585).
nonisolated func reloadWidgets(ofKinds kinds: [String]) {
    for kind in kinds {
        WidgetCenter.shared.reloadTimelines(ofKind: kind)
    }
}
