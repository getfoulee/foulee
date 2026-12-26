import Foundation
import Testing
@testable import FouleeDomain

/// A leg of a watch outing Santé has not taken, on disk (#1715).
@Suite("Unsaved leg record")
struct UnsavedLegRecordTests {
    private let outing = UUID()

    private func journal() -> OutingJournal {
        OutingJournal(directory: FileManager.default.temporaryDirectory.appending(path: "UnsavedLegs-\(UUID().uuidString)"))
    }

    private func record(index: Int, from start: TimeInterval, to end: TimeInterval) -> UnsavedLegRecord {
        let segment = WatchWorkoutSegment(
            id: UUID(),
            activity: index.isMultiple(of: 2) ? .walking : .running,
            start: referenceNoon.addingTimeInterval(start),
            end: referenceNoon.addingTimeInterval(end),
            steps: 420,
            distanceMeters: 310.5,
            activeCalories: 21,
            pausedDuration: 12,
            averageHeartRate: 118
        )
        return UnsavedLegRecord(segment, as: OutingLeg(outingID: outing, index: index))
    }

    @Test("A leg is read back as it was kept, oldest first, and forgotten one at a time")
    func roundTrip() {
        let journal = journal()
        defer { try? FileManager.default.removeItem(at: journal.directory) }
        let walk = record(index: 0, from: 0, to: 300)
        let run = record(index: 1, from: 300, to: 420)
        journal.keepUnsavedLeg(run)
        journal.keepUnsavedLeg(walk)
        journal.keepUnsavedLeg(walk)

        #expect(journal.unsavedLegs() == [walk, run])
        journal.forgetUnsavedLeg(walk.leg)
        #expect(journal.unsavedLegs() == [run])
        journal.forgetUnsavedLeg(run.leg)
        #expect(journal.unsavedLegs().isEmpty)
    }

    @Test("Santé has the leg when one of the outing's legs ends at the same second")
    func recognisedBySantesEnd() {
        let walk = record(index: 0, from: 0, to: 300)
        var saved = walk.segment
        saved.id = UUID()
        saved.end = referenceNoon.addingTimeInterval(300.4)
        #expect(walk.isSaved(among: [saved]))

        saved.end = referenceNoon.addingTimeInterval(302)
        #expect(!walk.isSaved(among: [saved]))
        #expect(!walk.isSaved(among: []))
    }

    @Test("Written again, the leg carries its place in the outing, its sport and its own figures")
    func metadata() {
        let run = record(index: 1, from: 300, to: 420)
        let metadata = run.workoutMetadata
        #expect(OutingLeg(metadata: metadata) == OutingLeg(outingID: outing, index: 1))
        #expect(metadata[FouleeWorkoutMetadata.sport] as? String == SportID.running.rawValue)
        #expect(metadata[FouleeWorkoutMetadata.steps] as? Int == 420)
        #expect(metadata[FouleeWorkoutMetadata.distanceMeters] as? Double == 310.5)
        #expect(metadata[FouleeWorkoutMetadata.calories] as? Int == 21)
    }
}
