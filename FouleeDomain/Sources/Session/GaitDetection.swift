import Foundation

/// Who decides between walking and running for the rest of an outing (#1329,
/// ADR 0002 D12): the watch, from the pace, or the wearer, who kept a sport.
///
/// `nil` on the snapshot for a sport that never switches by itself — a hike,
/// a ride, a swim: there is nothing to keep.
nonisolated public enum GaitDetection: Equatable, Sendable {
    /// The watch follows the pace; « Garder » would keep `recording`, the
    /// sport the leg in flight is recorded as.
    case automatic(recording: SessionActivity)
    /// The wearer kept this sport: no automatic change until the end, or
    /// until « Détection auto ».
    case kept(SessionActivity)

    /// Whether the wearer kept the sport.
    public var isKept: Bool {
        guard case .kept = self else { return false }
        return true
    }
}
