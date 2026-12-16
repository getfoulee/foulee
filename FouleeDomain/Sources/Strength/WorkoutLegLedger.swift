import Foundation

/// A workout of Santé stamped with its outing leg (#316), as the iPhone saw
/// it added (#890).
nonisolated public struct WorkoutLegLink: Codable, Equatable, Sendable {
    public var workoutID: UUID
    public var outingID: UUID
    public var legIndex: Int

    public init(workoutID: UUID, leg: OutingLeg) {
        self.workoutID = workoutID
        outingID = leg.outingID
        legIndex = leg.index
    }

    public var leg: OutingLeg {
        OutingLeg(outingID: outingID, index: legIndex)
    }
}

/// What changed among Santé's workouts since the last read (#890): those
/// added with a leg, the identifiers of those deleted, and where the next
/// read starts (an archived `HKQueryAnchor`, opaque here).
nonisolated public struct WorkoutChanges: Equatable, Sendable {
    public var added: [WorkoutLegLink]
    public var deleted: [UUID]
    public var anchor: Data?

    public init(added: [WorkoutLegLink], deleted: [UUID], anchor: Data?) {
        self.added = added
        self.deleted = deleted
        self.anchor = anchor
    }
}

/// The legs of the workouts still in Santé, as the iPhone followed them
/// (#890). A session's detail is tied to its leg (ADR 0023, D2), but Santé
/// names a deleted workout by its identifier alone: this ledger keeps the
/// link between the two, so that a deletion forgets the right sets.
nonisolated public struct WorkoutLegLedger: Codable, Equatable, Sendable {
    /// Kept at most, oldest dropped first: years of sessions, twice the
    /// details kept (`SessionDetails.limit`), walks included. A workout
    /// dropped here keeps its detail if it is deleted later.
    public static let limit = 2_000

    /// Oldest first.
    public private(set) var links: [WorkoutLegLink]
    /// Where the next read of Santé's changes starts; `nil` reads every
    /// workout.
    public private(set) var anchor: Data?

    public init(links: [WorkoutLegLink] = [], anchor: Data? = nil) {
        self.links = links
        self.anchor = anchor
    }

    /// Takes in `changes` and returns the legs whose details to forget: those
    /// of the workouts deleted, unless a workout still in Santé carries the
    /// same leg. A deleted workout the ledger never saw forgets nothing, so
    /// no session still in Santé loses its detail.
    public mutating func apply(_ changes: WorkoutChanges) -> [OutingLeg] {
        let deleted = Set(changes.deleted)
        let removed = links.filter { deleted.contains($0.workoutID) }.map(\.leg)
        var kept = links.filter { !deleted.contains($0.workoutID) }
        var known = Set(kept.map(\.workoutID))
        for link in changes.added where !deleted.contains(link.workoutID) && known.insert(link.workoutID).inserted {
            kept.append(link)
        }
        links = Array(kept.suffix(Self.limit))
        anchor = changes.anchor
        let carried = Set(links.map(\.leg))
        var forgotten: [OutingLeg] = []
        for leg in removed where !carried.contains(leg) && !forgotten.contains(leg) {
            forgotten.append(leg)
        }
        return forgotten
    }
}
