import SwiftUI

public extension EnvironmentValues {
    /// Whether the figures below hide while the iPhone is locked (#717), set
    /// once at the root of a widget or a Live Activity from
    /// `LockScreenPrivacy`.
    @Entry var hidesFiguresWhenLocked = false
}

public extension View {
    /// A figure the Lock Screen may hide (#717): privacy-sensitive when the
    /// user turned on « Masquer les chiffres », so the system redacts it while
    /// the device is locked; drawn as before otherwise. VoiceOver reads it as
    /// it is drawn, redacted or not.
    func lockScreenFigure() -> some View {
        modifier(LockScreenFigure())
    }
}

private struct LockScreenFigure: ViewModifier {
    @Environment(\.hidesFiguresWhenLocked) private var hidesFiguresWhenLocked

    func body(content: Content) -> some View {
        content.privacySensitive(hidesFiguresWhenLocked)
    }
}
