import FouleeDomain
import Foundation
import Testing
@testable import FouleeWatch

/// A leg a change of sport could not save outlives the app (#1715): it is
/// kept on disk, and a launch writes it from there, or finds it in Santé.
@Suite("Watch unsaved legs on disk")
struct WatchUnsavedLegDiskTests {
    private let base = ManualClock.origin
    private let outing = UUID()

    private func journal() -> OutingJournal {
        OutingJournal(directory: FileManager.default.temporaryDirectory.appending(path: "WatchLegs-\(UUID().uuidString)"))
    }

    private func forget(_ journal: OutingJournal) {
        try? FileManager.default.removeItem(at: journal.directory)
    }

    /// The outing's first leg, a walk of a minute, as an app that died kept it.
    private var walk: UnsavedLegRecord {
        let segment = WatchWorkoutSegment(
            id: UUID(),
            activity: .walking,
            start: base,
            end: base.addingTimeInterval(60),
            steps: 90,
            distanceMeters: 70,
            activeCalories: 5
        )
        return UnsavedLegRecord(segment, as: OutingLeg(outingID: outing, index: 0))
    }

    private func relaunch(on journal: OutingJournal) -> WorkoutHealthKitStub {
        let stub = WorkoutHealthKitStub()
        stub.legJournal = journal
        return stub
    }

    @Test("A leg a change of sport could not save is kept on disk until Santé has it")
    func keptUntilSaved() async throws {
        let journal = journal()
        defer { forget(journal) }
        let stub = relaunch(on: journal)
        let store = await stub.walkTurningIntoARun()
        store.leg.totals = WatchActivityTotals(elapsed: 60, steps: 90, distanceMeters: 70, activeCalories: 5)
        stub.finishError = StubError()
        await store.splitIfDue(at: WorkoutHealthKitStub.runDue)
        stub.finishError = nil

        let kept = journal.unsavedLegs()
        try #require(kept.count == 1)
        #expect(kept[0].leg == OutingLeg(outingID: store.outingID, index: 0))
        #expect(kept[0].segment == store.finishedLegs.first)
        #expect(kept[0].segment.distanceMeters == 70)
        #expect(stub.outingLegs.last == OutingLeg(outingID: store.outingID, index: 1))

        await store.stop()
        #expect(journal.unsavedLegs().isEmpty)
        #expect(stub.legWritesAsked == 0, "saved from its builder, not from its record")
    }

    @Test("A launch writes from its record the leg an app that died left unsaved")
    func relaunchWritesTheLeg() async {
        let journal = journal()
        defer { forget(journal) }
        let record = walk
        journal.keepUnsavedLeg(record)
        let stub = relaunch(on: journal)
        let store = stub.makeStore()

        await store.recover()
        await waitUntil { journal.unsavedLegs().isEmpty }

        #expect(stub.legsWritten == [record])
        #expect(stub.savedLegsAsked == [outing])
        #expect(store.state == .idle)
    }

    @Test("A leg Santé took after all is forgotten, not written a second time")
    func relaunchRecognisesTheLeg() async {
        let journal = journal()
        defer { forget(journal) }
        let record = walk
        journal.keepUnsavedLeg(record)
        let stub = relaunch(on: journal)
        var saved = record.segment
        saved.id = UUID()
        stub.savedLegs = [saved]
        let store = stub.makeStore()

        await store.recover()
        await waitUntil { journal.unsavedLegs().isEmpty }

        #expect(stub.legWritesAsked == 0)
    }

    @Test("A leg stays on disk when Santé cannot be read, and is asked about once per launch")
    func keptWhenSanteCannotBeRead() async {
        let journal = journal()
        defer { forget(journal) }
        journal.keepUnsavedLeg(walk)
        let stub = relaunch(on: journal)
        stub.savedLegs = nil
        let store = stub.makeStore()

        await store.recover()
        await waitUntil { stub.savedLegsAsked.count == 1 }
        // A second launch signal in the same process.
        await store.recover()
        for _ in 0..<50 { await Task.yield() }

        #expect(stub.savedLegsAsked.count == 1)
        #expect(stub.legWritesAsked == 0)
        #expect(journal.unsavedLegs().count == 1)
    }

    @Test("A leg stays on disk when Santé refuses its write")
    func keptWhenSanteRefuses() async {
        let journal = journal()
        defer { forget(journal) }
        journal.keepUnsavedLeg(walk)
        let stub = relaunch(on: journal)
        stub.saveLegError = StubError()
        let store = stub.makeStore()

        await store.recover()
        await waitUntil { stub.legWritesAsked == 1 }
        for _ in 0..<50 { await Task.yield() }

        #expect(stub.legsWritten.isEmpty)
        #expect(journal.unsavedLegs().count == 1)
    }

    @Test("A session picked up counts the leg its outing left unsaved")
    func recoveredOutingCountsTheLeg() async throws {
        let journal = journal()
        defer { forget(journal) }
        let record = walk
        journal.keepUnsavedLeg(record)
        let stub = relaunch(on: journal)
        stub.clock.advance(by: 120)
        stub.recoverable = RecoverableSession(
            activity: .running,
            startedAt: base.addingTimeInterval(60),
            leg: OutingLeg(outingID: outing, index: 1),
            elapsed: 60
        )
        let store = stub.makeStore()

        await store.recover()

        let metrics = try #require(store.state.activeMetrics)
        #expect(metrics.legs.map(\.activity) == [.walking, .running])
        #expect(metrics.legs.first == record.segment)
        await waitUntil { journal.unsavedLegs().isEmpty }
        #expect(stub.legsWritten == [record])
    }
}
