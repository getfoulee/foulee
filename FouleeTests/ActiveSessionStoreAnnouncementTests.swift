import Clocks
import Dependencies
import FouleeDomain
import Foundation
import Testing
@testable import Foulee

/// What the phone says aloud during its own session (#1143).
@Suite("Phone session announcements")
struct ActiveSessionStoreAnnouncementTests {
    private let start = Date(timeIntervalSince1970: 1_700_000_000)

    /// Lines said, recorded as the client hears them.
    private func speech(enabled: Bool, heard: LockedRef<[String]>) -> SpeechClient {
        SpeechClient(isEnabled: { enabled }, say: { line in heard.set(heard.value + [line]) })
    }

    /// The lines are said from a task: yields until `count` have been heard.
    private func lines(_ heard: LockedRef<[String]>, count: Int) async -> [String] {
        for _ in 0..<1_000 where heard.value.count < count {
            await Task.yield()
        }
        return heard.value
    }

    @Test("Each kilometre crossed is announced once, in the watch's words")
    func kilometres() async {
        let heard = LockedRef<[String]>([])
        await withDependencies {
            $0.date = .constant(start)
            $0.pedometer = .testValue
            $0.healthWorkouts = .testValue
            $0.continuousClock = TestClock()
            $0.speech = speech(enabled: true, heard: heard)
        } operation: {
            let store = ActiveSessionStore()
            store.start()
            for (meters, seconds) in [(0.0, 0.0), (600, 200), (1_100, 360), (1_500, 500)] {
                store.noteKilometres(of: SessionRecord(startedAt: start, elapsed: seconds, distanceMeters: meters))
            }

            let said = await lines(heard, count: 1)
            #expect(said.count == 1)
            #expect(said.first?.hasPrefix("Kilomètre 1") == true)
        }
    }

    @Test("A pause and a resume are announced")
    func pauseAndResume() async {
        let heard = LockedRef<[String]>([])
        await withDependencies {
            $0.date = .constant(start)
            $0.pedometer = .testValue
            $0.healthWorkouts = .testValue
            $0.continuousClock = TestClock()
            $0.speech = speech(enabled: true, heard: heard)
        } operation: {
            let store = ActiveSessionStore()
            store.start()
            await store.pause()
            store.resume()

            #expect(await lines(heard, count: 2) == [SpokenCue.paused(), SpokenCue.resumed()])
        }
    }

    @Test("With the announcements off, nothing is said")
    func silentWhenOff() async {
        let heard = LockedRef<[String]>([])
        await withDependencies {
            $0.date = .constant(start)
            $0.pedometer = .testValue
            $0.healthWorkouts = .testValue
            $0.continuousClock = TestClock()
            $0.speech = speech(enabled: false, heard: heard)
        } operation: {
            let store = ActiveSessionStore()
            store.start()
            store.noteKilometres(of: SessionRecord(startedAt: start))
            store.noteKilometres(of: SessionRecord(startedAt: start, elapsed: 400, distanceMeters: 1_200))
            await store.pause()

            #expect(await lines(heard, count: 1).isEmpty)
        }
    }
}
