import SwiftUI

extension View {
    /// The card a screen opens from (#918): the screen grows out of it.
    func zoomSource<ID: Hashable>(id: ID, in namespace: Namespace.ID?) -> some View {
        modifier(ZoomSource(id: id, namespace: namespace))
    }

    /// A sheet that grows out of the card it was opened from (#918), and
    /// simply slides up with « Réduire les animations ».
    func zoomTransition<ID: Hashable>(from id: ID, in namespace: Namespace.ID?) -> some View {
        modifier(ZoomDestination(id: id, namespace: namespace))
    }
}

private struct ZoomSource<ID: Hashable>: ViewModifier {
    let id: ID
    let namespace: Namespace.ID?

    func body(content: Content) -> some View {
        if let namespace {
            content.matchedTransitionSource(id: id, in: namespace)
        } else {
            content
        }
    }
}

private struct ZoomDestination<ID: Hashable>: ViewModifier {
    let id: ID
    let namespace: Namespace.ID?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        if let namespace, !reduceMotion {
            content.navigationTransition(.zoom(sourceID: id, in: namespace))
        } else {
            content
        }
    }
}
