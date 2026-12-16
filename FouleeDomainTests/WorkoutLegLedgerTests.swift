import FouleeDomain
import Foundation
import Testing

/// Which sets a workout deleted from Santé takes with it (#890).
@Suite("Workout leg ledger")
struct WorkoutLegLedgerTests {
    private let anchor = Data([1, 2, 3])

    private func link(_ leg: OutingLeg, workout: UUID = UUID()) -> WorkoutLegLink {
        WorkoutLegLink(workoutID: workout, leg: leg)
    }

    @Test("A deleted workout forgets its leg's details, and only those")
    func deletedForgetsItsLeg() throws {
        let first = OutingLeg(outingID: UUID(), index: 0)
        let second = OutingLeg(outingID: first.outingID, index: 1)
        let firstLink = link(first)
        var ledger = WorkoutLegLedger()
        #expect(ledger.apply(WorkoutChanges(added: [firstLink, link(second)], deleted: [], anchor: anchor)).isEmpty)

        let forgotten = ledger.apply(WorkoutChanges(added: [], deleted: [firstLink.workoutID], anchor: nil))
        #expect(forgotten == [first])
        #expect(ledger.links.map(\.leg) == [second])
    }

    @Test("A deleted workout the ledger never saw forgets nothing")
    func unknownForgetsNothing() {
        var ledger = WorkoutLegLedger(links: [link(OutingLeg(outingID: UUID(), index: 0))])
        #expect(ledger.apply(WorkoutChanges(added: [], deleted: [UUID()], anchor: nil)).isEmpty)
        #expect(ledger.links.count == 1)
    }

    @Test("A leg another workout in Santé still carries keeps its details")
    func legStillCarriedIsKept() {
        let leg = OutingLeg(outingID: UUID(), index: 0)
        let copy = link(leg)
        var ledger = WorkoutLegLedger(links: [link(leg), copy])
        let deleted = ledger.links[0].workoutID
        #expect(ledger.apply(WorkoutChanges(added: [], deleted: [deleted], anchor: nil)).isEmpty)
        #expect(ledger.links == [copy])
    }

    @Test("A workout read twice is linked once, and the anchor follows")
    func addedOnceAnchorKept() {
        let added = link(OutingLeg(outingID: UUID(), index: 0))
        var ledger = WorkoutLegLedger()
        _ = ledger.apply(WorkoutChanges(added: [added], deleted: [], anchor: nil))
        _ = ledger.apply(WorkoutChanges(added: [added], deleted: [], anchor: anchor))
        #expect(ledger.links == [added])
        #expect(ledger.anchor == anchor)
    }

    @Test("Past the limit, the oldest links go")
    func limitDropsOldest() throws {
        let links = (0...WorkoutLegLedger.limit).map { link(OutingLeg(outingID: UUID(), index: $0)) }
        var ledger = WorkoutLegLedger()
        _ = ledger.apply(WorkoutChanges(added: links, deleted: [], anchor: nil))
        #expect(ledger.links.count == WorkoutLegLedger.limit)
        let first = try #require(ledger.links.first)
        #expect(first == links[1])
    }

    @Test("The ledger survives its own storage")
    func roundTrip() throws {
        var ledger = WorkoutLegLedger()
        _ = ledger.apply(WorkoutChanges(added: [link(OutingLeg(outingID: UUID(), index: 2))], deleted: [], anchor: anchor))
        let data = try JSONEncoder().encode(ledger)
        #expect(try JSONStorage.decode(WorkoutLegLedger.self, from: data) == ledger)
    }
}
