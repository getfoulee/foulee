import FouleeDomain
import FouleeHealth
import Foundation
import Testing
@testable import FouleeWatch

/// « Mettre en pause » and « Reprendre la séance » on the iPhone (#1049).
@Suite("Watch pause from the iPhone")
struct WatchMirrorPauseTests {
    @Test("A pause and a resume from the iPhone act as the wrist's own")
    func pauseAndResume() async {
        let stub = WorkoutHealthKitStub()
        let store = stub.makeStore()
        await store.start(activity: .running)

        await store.handle(.pause, from: stub.handleIDs[0])
        #expect(store.isPaused)
        #expect(stub.pauseCalls == 1)

        await store.handle(.resume, from: stub.handleIDs[0])
        #expect(store.isPaused == false)
        #expect(stub.resumeCalls == 1)
    }

    @Test("A command a watch cannot read is dropped, the others kept")
    func unknownCommands() throws {
        let decoder = JSONDecoder()
        let data = [Data(#""pause""#.utf8), Data(#""rewind""#.utf8)]
        #expect(data.compactMap { try? decoder.decode(MirrorCommand.self, from: $0) } == [.pause])
    }
}
