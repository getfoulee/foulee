import Foundation

/// What a shared session's picture shows of its route (#1237), chosen in
/// Réglages › Affichage: the map like the detail's, the same with its start
/// and finish left out, or the route alone without a map.
nonisolated enum SharedRouteDisplay: String, CaseIterable, Codable, Sendable, Identifiable {
    case fullMap
    case hiddenEnds
    case routeOnly

    var id: String { rawValue }

    var label: String {
        switch self {
        case .fullMap: String(localized: "Carte complète")
        case .hiddenEnds: String(localized: "Départ et arrivée masqués")
        case .routeOnly: String(localized: "Parcours seul")
        }
    }
}
