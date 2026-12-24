import FouleeDomain
import Foundation
import SwiftUI
import Testing
@testable import FouleeWatch

/// The session's « Séance » page on the wrist as drawn (#728), at a 45 mm
/// watch's size: the board a walk and a run open on. The board alone, not the
/// page: `ImageRenderer` draws no `ScrollView`, and the page is one.
///
/// The clock is stopped — no `timerBasis` — so it shows its elapsed time
/// rather than a timer the system ticks against its own clock. A picture
/// runs no animation: the heart is drawn at rest.
/// Outside the suite below, which a system without references skips whole.
@Test("This watchOS has snapshot references")
func watchSnapshotReferencesExist() {
    Snapshot.requireReferences()
}

@Suite(
    "Watch workout snapshots",
    .enabled(if: Snapshot.isComparable(), "No watch references for this watchOS: run with SNAPSHOT_RECORD=1")
)
struct WatchWorkoutSnapshotTests {
    private static let screen = CGSize(width: 198, height: 242)

    private func metrics(_ activity: SessionActivity, distanceMeters: Double, steps: Int) -> WatchWorkoutMetrics {
        var metrics = WatchWorkoutMetrics(elapsed: 1_104, steps: steps, distanceMeters: distanceMeters, activeCalories: 108, heartRate: 112)
        metrics.activity = activity
        return metrics
    }

    private func board(_ metrics: WatchWorkoutMetrics) throws -> some View {
        let board = try #require(metrics.board())
        return WatchPaceBoard(metrics: metrics, board: board)
            .padding(.horizontal, 6)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(.black)
    }

    @Test("A walk's figures", arguments: [Snapshot.Look.dark, Snapshot.Look(colorScheme: .dark, dynamicType: .xxLarge)])
    @MainActor
    func walk(_ look: Snapshot.Look) throws {
        let walk = metrics(.walking, distanceMeters: 1_830, steps: 2_480)
        try Snapshot.check(board(walk), named: "board-walk", size: Self.screen, look: look)
    }

    @Test("A run's figures")
    @MainActor
    func run() throws {
        let run = metrics(.running, distanceMeters: 3_420, steps: 3_900)
        try Snapshot.check(board(run), named: "board-run", size: Self.screen, look: .dark)
    }

    /// A run after a walk (#1328): the sport's kilometres say « km de course »
    /// beside the session's, and the heart rate runs without zones over one
    /// faint track.
    @Test("A run after a walk, its heart rate without zones")
    @MainActor
    func runAfterWalk() throws {
        let start = Date(timeIntervalSinceReferenceDate: 0)
        var run = metrics(.running, distanceMeters: 3_420, steps: 3_900)
        run.legs = [
            WatchWorkoutSegment(
                id: UUID(), activity: .walking, start: start, end: start.addingTimeInterval(600),
                steps: 1_200, distanceMeters: 1_000, activeCalories: 40
            ),
            WatchWorkoutSegment(
                id: UUID(), activity: .running, start: start.addingTimeInterval(600), end: nil,
                steps: 2_700, distanceMeters: 2_420, activeCalories: 68
            ),
        ]
        run.activityTotals = WatchActivityTotals(elapsed: 504, distanceMeters: 2_420)
        run.heartRateTrace = (0..<36).map { index in
            HeartRateReading(date: start.addingTimeInterval(Double(index) * 5), bpm: 118 + index / 2 + (index % 3) * 2)
        }
        try Snapshot.check(board(run), named: "board-run-after-walk", size: Self.screen, look: .dark)
    }
}
