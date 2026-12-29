import FouleeDesignSystem
import FouleeDomain
import FouleeLiveActivityModel
import Foundation
import SwiftUI
import Testing

/// The outing's Live Activity as drawn (#728): the Lock Screen row, the
/// expanded Dynamic Island's two regions and the compact island.
///
/// Every state is paused: a running clock and countdown are texts the
/// system ticks against its own clock, a paused one is frozen at its value.
@MainActor
@Suite(
    "Live Activity snapshots",
    .enabled(if: Snapshot.isComparable(), "No Live Activity references for this iOS: run with SNAPSHOT_RECORD=1")
)
struct LiveActivitySnapshotTests {
    private static let lockScreen = CGSize(width: 360, height: 130)
    private static let expandedTrailing = CGSize(width: 120, height: 64)
    private static let expandedBottom = CGSize(width: 340, height: 64)
    private static let compact = CGSize(width: 126, height: 36)
    private static let small = CGSize(width: 180, height: 70)

    private static let start = Date(timeIntervalSinceReferenceDate: 819_000_000)

    /// 18 min 24 s into a walk, paused.
    private let walk = SessionActivityState(
        timerBasis: start,
        pausedAt: start.addingTimeInterval(1_104),
        elapsed: 1_104,
        steps: 2_480,
        distanceKm: 1.83,
        activeCalories: 108,
        climbMeters: 24,
        descentMeters: 12
    )

    private let attributes = SessionActivityAttributes(goalMinutes: 30, activity: .walking)

    /// The banner's background, Encre in every mode (#1421): the activity's
    /// `activityBackgroundTint`, which a picture drawn outside ActivityKit
    /// does not have.
    private func banner(_ view: some View) -> some View {
        view.frame(maxWidth: .infinity, maxHeight: .infinity).background(FouleeColor.inkSurface)
    }

    @Test("Lock Screen, a walk", arguments: Snapshot.Look.all)
    func lockScreenWalk(_ look: Snapshot.Look) throws {
        let view = LockScreenView(state: walk, attributes: attributes).padding(14)
        try Snapshot.check(banner(view), named: "lockscreen-walk", size: Self.lockScreen, look: look)
    }

    /// « Masquer les chiffres », iPhone locked (#717).
    @Test("Lock Screen, a walk whose figures are hidden")
    func lockScreenLocked() throws {
        var hiding = attributes
        hiding.hidesFiguresWhenLocked = true
        let view = LockScreenView(state: walk, attributes: hiding).padding(14)
            .redacted(reason: .privacy)
            .environment(\.hidesFiguresWhenLocked, true)
        try Snapshot.check(banner(view), named: "lockscreen-walk-locked", size: Self.lockScreen)
    }

    /// The paused walk with « Reprendre » beside it (#1317) in Soleil (#1421),
    /// as the iPhone's own outing and an Apple Watch's draw it.
    @Test("Lock Screen, a walk with its pause button", arguments: [Snapshot.Look.light, .largeText])
    func lockScreenPauseButton(_ look: Snapshot.Look) throws {
        var pausable = attributes
        pausable.offersPause = true
        let view = LockScreenView(state: walk, attributes: pausable).padding(14)
        try Snapshot.check(banner(view), named: "lockscreen-pause-button", size: Self.lockScreen, look: look)
    }

    /// A strap paired with the iPhone (#1222), beside « Reprendre », where
    /// the row has the least room: a run, which also tells its pace.
    @Test("Lock Screen, a run with a heart-rate sensor", arguments: [Snapshot.Look.light, .largeText])
    func lockScreenHeartRate(_ look: Snapshot.Look) throws {
        var pausable = SessionActivityAttributes(goalMinutes: 30, activity: .running)
        pausable.offersPause = true
        var run = walk
        run.recentPaceSecondsPerKm = 332
        run.heartRate = 142
        let view = LockScreenView(state: run, attributes: pausable).padding(14)
        try Snapshot.check(banner(view), named: "lockscreen-heart-rate", size: Self.lockScreen, look: look)
    }

    /// Ten minutes without a word from the app: the row drawn back, no
    /// button, « Ouvre Foulée » in its place. Drawn on the paused state like
    /// every picture here, for its frozen clock, though a paused outing
    /// never goes stale.
    @Test("Lock Screen, a stale walk", arguments: [Snapshot.Look.light, .largeText])
    func lockScreenStale(_ look: Snapshot.Look) throws {
        var pausable = attributes
        pausable.offersPause = true
        let view = LockScreenView(state: walk, attributes: pausable, isStale: true).padding(14)
        try Snapshot.check(banner(view), named: "lockscreen-stale", size: Self.lockScreen, look: look)
    }

    @Test("Expanded Dynamic Island, stale")
    func expandedStale() throws {
        var pausable = attributes
        pausable.offersPause = true
        let view = HStack {
            ExpandedSessionCells(state: walk, attributes: pausable).dimmed(whenStale: true)
            SessionTrailingControl(state: walk, attributes: pausable, isStale: true)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.black)
        try Snapshot.check(view, named: "island-expanded-bottom-stale", size: Self.expandedBottom, look: .dark)
    }

    @Test("Smart Stack and CarPlay, stale")
    func smallStale() throws {
        let view = SmallSessionView(state: walk, attributes: attributes, isStale: true)
        try Snapshot.check(banner(view), named: "small-stale", size: Self.small, look: .light)
    }

    @Test("Lock Screen, a sport without a distance")
    func lockScreenWithoutDistance() throws {
        let caloriesOnly = SessionActivityAttributes(goalMinutes: 30, activity: nil, metrics: [.calories], showsElevation: false)
        let view = LockScreenView(state: walk, attributes: caloriesOnly).padding(14)
        try Snapshot.check(banner(view), named: "lockscreen-calories", size: Self.lockScreen)
    }

    @Test("Expanded Dynamic Island", arguments: [Snapshot.Look.dark, .largeText])
    func expanded(_ look: Snapshot.Look) throws {
        // The island is black whatever the phone's appearance.
        let island = Snapshot.Look(colorScheme: .dark, dynamicType: look.dynamicType)
        try Snapshot.check(
            ExpandedSessionFigures(state: walk, attributes: attributes).frame(maxWidth: .infinity, maxHeight: .infinity).background(.black),
            named: "island-expanded-trailing", size: Self.expandedTrailing, look: island
        )
        try Snapshot.check(
            ExpandedSessionCells(state: walk, attributes: attributes).frame(maxWidth: .infinity, maxHeight: .infinity).background(.black),
            named: "island-expanded-bottom", size: Self.expandedBottom, look: island
        )
    }

    @Test("Compact Dynamic Island")
    func compact() throws {
        let view = HStack {
            Image(systemName: FouleeIcon.pause)
            Spacer()
            CompactSessionClock(state: walk)
        }
        .padding(.horizontal, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.black)
        try Snapshot.check(view, named: "island-compact", size: Self.compact, look: .dark)
    }
}
