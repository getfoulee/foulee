import SwiftUI

extension View {
    /// `.animation(_:value:)` that gives way to « Réduire les animations »
    /// (issue #598): the change lands at once instead of travelling. Shared
    /// with the watch (issue #1335).
    public func motionAnimation<Value: Equatable>(_ animation: Animation, value: Value) -> some View {
        modifier(MotionAnimation(animation: animation, value: value))
    }

    /// `.transition(_:)` that fades instead of travelling under « Réduire les
    /// animations » (issue #1335): a step, a toast or a card still comes and
    /// goes, without sliding or growing.
    public func motionTransition(_ transition: AnyTransition) -> some View {
        modifier(MotionTransition(transition: transition))
    }
}

private struct MotionAnimation<Value: Equatable>: ViewModifier {
    let animation: Animation
    let value: Value
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.animation(reduceMotion ? nil : animation, value: value)
    }
}

private struct MotionTransition: ViewModifier {
    let transition: AnyTransition
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.transition(reduceMotion ? .opacity : transition)
    }
}
