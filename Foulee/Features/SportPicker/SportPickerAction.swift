import FouleeDomain

/// What « Quel sport ? » ends with (#1414): a row chose its sport, a row's
/// round button started it, or the sheet was closed.
enum SportPickerAction: Equatable {
    /// The row: the sport the home's buttons start next. Starts nothing.
    case choose(SessionActivity)
    /// The round button: start this sport now, on the watch when its label
    /// said so.
    case start(SessionActivity, onWatch: Bool)
    /// « × », or the sheet swiped away.
    case close
}

/// The first touch in a sheet wins (#1414): the sheet keeps answering for
/// the instant it takes to slide away, so a quick second tap, on the same
/// row or another, must not choose or start a second time.
struct SportPickerLatch {
    private(set) var action: SportPickerAction?

    /// `true` for the sheet's first action, `false` for every later one.
    mutating func claim(_ action: SportPickerAction) -> Bool {
        guard self.action == nil else { return false }
        self.action = action
        return true
    }
}
