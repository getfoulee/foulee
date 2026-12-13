import FouleeDomain
import SwiftUI

/// « Sur ma Watch » or « Sur l'iPhone », for a sport the watch counts better
/// (#1081): a strength session started on the iPhone counted no set, so with
/// the watch app installed the home asks, as its own card does (ADR 0003).
private struct WhereToStart: ViewModifier {
    @Binding var sport: SessionActivity?
    var onWatch: (SessionActivity) -> Void
    var onPhone: (SessionActivity) -> Void

    func body(content: Content) -> some View {
        content.confirmationDialog(
            Text("Où lancer ta séance ?"),
            isPresented: Binding(get: { sport != nil }, set: { if !$0 { sport = nil } }),
            titleVisibility: .visible,
            presenting: sport
        ) { sport in
            Button("\(sport.label) sur ma Watch") { onWatch(sport) }
            Button("Sur l'iPhone") { onPhone(sport) }
            Button("Annuler", role: .cancel) {}
        } message: { _ in
            Text("Ta montre compte ce que l'iPhone ne peut pas mesurer.")
        }
    }
}

extension View {
    func whereToStart(
        _ sport: Binding<SessionActivity?>,
        onWatch: @escaping (SessionActivity) -> Void,
        onPhone: @escaping (SessionActivity) -> Void
    ) -> some View {
        modifier(WhereToStart(sport: sport, onWatch: onWatch, onPhone: onPhone))
    }
}
