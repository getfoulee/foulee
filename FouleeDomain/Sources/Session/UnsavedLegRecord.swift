import Foundation

/// A leg of a watch outing whose workout Santé has not taken (#1715), as the
/// watch keeps it on disk: the leg's place in its outing and its figures.
///
/// A change of sport that could not save the leg keeps its builder for the
/// end of the outing. The builder lives in memory only: once the app is
/// gone, this record is what is left to write the leg from, and to tell
/// whether Santé took it in the end.
nonisolated public struct UnsavedLegRecord: Codable, Equatable, Sendable {
    public var outingID: UUID
    /// The leg's place in its outing, as `OutingLeg` stamps it.
    public var index: Int
    /// The leg as the outing's list holds it, closed.
    public var segment: WatchWorkoutSegment

    public init(_ segment: WatchWorkoutSegment, as leg: OutingLeg) {
        outingID = leg.outingID
        index = leg.index
        self.segment = segment
    }

    public var leg: OutingLeg {
        OutingLeg(outingID: outingID, index: index)
    }

    /// Whether Santé has the leg among `legs`, the legs it holds for the
    /// outing: same end, to the second, as HealthKit gives a date back. A
    /// save that answered after its deadline leaves the leg both in Santé
    /// and here.
    public func isSaved(among legs: [WatchWorkoutSegment]) -> Bool {
        segment.end.map(legs.holdsLeg(endingAt:)) ?? false
    }

    /// What the leg's workout carries when it is written from this record:
    /// its place in the outing, its sport, and its own steps, distance and
    /// energy under the keys the iPhone reads first. Metadata, not samples:
    /// the watch wrote the samples while the leg ran, and a second copy
    /// would count the day twice.
    public var workoutMetadata: [String: Any] {
        let figures: [String: Any] = [
            FouleeWorkoutMetadata.steps: segment.steps,
            FouleeWorkoutMetadata.distanceMeters: segment.distanceMeters,
            FouleeWorkoutMetadata.calories: segment.activeCalories
        ]
        return figures
            .merging(leg.metadata) { own, _ in own }
            .merging(segment.activity.sport.workoutMetadata) { own, _ in own }
    }
}

nonisolated public extension [WatchWorkoutSegment] {
    /// Whether one of these legs, read back from Santé, ends at `end`: to
    /// the second, as HealthKit gives a date back.
    func holdsLeg(endingAt end: Date) -> Bool {
        contains { $0.end.map { abs($0.timeIntervalSince(end)) < 1 } ?? false }
    }
}
