import SwiftUI

extension View {
    /// Gives a control drawn smaller than 44 pt a 44 × 44 pt touch area
    /// (issue #1335, Apple's minimum) without moving or redrawing anything:
    /// the area grows around the drawing while the layout keeps its size, so
    /// the extra points reach into the margin around the control.
    public func touchTarget(drawn side: CGFloat) -> some View {
        let inset = max(0, (44 - side) / 2)
        return padding(inset)
            .contentShape(Rectangle())
            .padding(-inset)
    }
}
