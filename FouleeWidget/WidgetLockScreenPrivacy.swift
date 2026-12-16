import FouleeDesignSystem
import FouleeDomain
import SwiftUI

extension View {
    /// Whether this widget's figures hide while the iPhone is locked (#717),
    /// as Réglages left it in the app group; each figure opts in with
    /// `lockScreenFigure()`.
    func lockScreenPrivacy() -> some View {
        environment(\.hidesFiguresWhenLocked, LockScreenPrivacy.hidesFigures(in: LockScreenPrivacy.appGroup))
    }
}
