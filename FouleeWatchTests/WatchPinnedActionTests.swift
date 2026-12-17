import FouleeDomain
import SwiftUI
import Testing
@testable import FouleeWatch

/// A screen's pinned action spans the screen, however short its content
/// (#1080).
@Suite("Watch pinned action")
@MainActor
struct WatchPinnedActionTests {
    @Test("A short recap still gives the pinned button the whole screen")
    func shortContentFillsTheScreen() throws {
        let screen = CGSize(width: 208, height: 248)
        let view = Text("0 séries")
            .pinnedAction { Button("Terminer") {} }
        let renderer = ImageRenderer(content: view)
        renderer.proposedSize = ProposedViewSize(screen)
        let image = try #require(renderer.uiImage)
        #expect(image.size == screen)
    }
}

/// No main action of a strength session at the end of a scroll (#1330).
@Suite("Watch strength pinned actions")
@MainActor
struct WatchStrengthPinnedActionTests {
    /// What the actions did — a reference type so the escaping closures can
    /// record into it.
    final class Taps {
        var saved: [Int] = []
        var resumed = 0
    }

    @Test("« Prêt » is pinned below the objective, which keeps the last time's figures")
    func readyIsPinned() throws {
        let taps = Taps()
        let entry = WatchSetEntry(
            reps: 10,
            loadKilograms: 40,
            equipment: .barbell,
            title: "Objectif",
            lastTime: "10 × 40 kg",
            confirmTitle: "Prêt"
        ) { reps, _ in taps.saved.append(reps) }
        let scrolled = try #require(ViewTreeProbe.scrolledRegion(in: entry.body))

        #expect(ViewTreeProbe.contains(WatchSetConfirmButton.self, in: scrolled) == false)
        try #require(ViewTreeProbe.first(WatchSetConfirmButton.self, in: entry.body)).save()
        // The last time's reps, saved as they were filled in, on the tap.
        #expect(taps.saved == [10])
    }

    @Test("Paused, the pinned action is « Reprendre »", arguments: [false, true])
    func pausedResumes(duringSet: Bool) throws {
        let taps = Taps()
        let status = StrengthStatus(
            sets: 1,
            setStartedAt: duringSet ? Date(timeIntervalSince1970: 1_800_000_000) : nil,
            rest: RestDuration(seconds: 90)
        )
        let paused = WatchStrengthPrimaryAction(
            status: status,
            isPaused: true,
            onStart: {},
            onFinishSet: {},
            onRest: {},
            onResume: { taps.resumed += 1 }
        )
        try #require(ViewTreeProbe.first(WatchStrengthResumeButton.self, in: paused.body)).resume()
        #expect(taps.resumed == 1)

        let running = WatchStrengthPrimaryAction(status: status, onStart: {}, onFinishSet: {}, onRest: {})
        #expect(ViewTreeProbe.contains(WatchStrengthResumeButton.self, in: running.body) == false)
    }
}
