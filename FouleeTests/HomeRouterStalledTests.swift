import Dependencies
import FouleeDomain
import Foundation
import Testing
@testable import Foulee

/// What never reaches the screen does not hold the home's line, and a
/// shortcut's start that waits under a sheet is said (#1727).
@Suite("HomeRouter, stalled and waiting")
struct HomeRouterStalledTests {
    private static let asked = referenceNoon

    private let week = HomeSheet.recap(RecapRequest(kind: .week))
    private let shortcut = HomeStart(activity: .running, isShortcut: true, askedAt: asked)

    // MARK: A presentation that never reaches the screen

    /// A router and the clock it reads, to move by hand.
    private func routerWithClock() -> (HomeRouter, LockIsolated<Date>) {
        let asked = Self.asked
        let now = LockIsolated(asked)
        let router = withDependencies {
            $0.date = DateGenerator { now.value }
        } operation: {
            HomeRouter()
        }
        return (router, now)
    }

    private var whatsNew: HomeSheet {
        .whatsNew(WhatsNewRelease(version: "1.0", items: []))
    }

    /// The « Nouveautés » put up under the system's Health sheet never
    /// appear: the session's screen must still rise (#1727).
    @Test("A sheet that never reached the screen gives its place to the session, and comes back after it")
    func stalledSheetYieldsToTheSession() {
        let (router, now) = routerWithClock()
        router.open(whatsNew)
        now.withValue { $0 += HomeRouter.appearMaxWait + 1 }

        router.sessionChanged(onScreen: true)
        #expect(router.cover == .session)
        #expect(router.sheet == nil)
        #expect(router.queue == [.sheet(whatsNew)])

        router.appeared()
        router.sessionChanged(onScreen: false)
        router.dismissed()
        #expect(router.sheet == whatsNew)
    }

    @Test("A sheet that never reached the screen goes last in line, behind what already waited")
    func stalledSheetGoesLast() {
        let (router, now) = routerWithClock()
        router.open(whatsNew)
        router.open(week)
        now.withValue { $0 += HomeRouter.appearMaxWait + 1 }

        router.open(.settings)
        #expect(router.sheet == week)
        #expect(router.queue == [.sheet(.settings), .sheet(whatsNew)])
    }

    @Test("A sheet still on its way to the screen keeps its place")
    func risingSheetKeepsItsPlace() {
        let (router, now) = routerWithClock()
        router.open(whatsNew)
        now.withValue { $0 += HomeRouter.appearMaxWait - 1 }
        router.open(.settings)
        #expect(router.sheet == whatsNew)
        #expect(router.queue == [.sheet(.settings)])
    }

    @Test("A sheet on screen keeps its place however long it stays")
    func shownSheetKeepsItsPlace() {
        let (router, now) = routerWithClock()
        router.open(.settings)
        router.appeared()
        now.withValue { $0 += 600 }
        router.open(week)
        #expect(router.sheet == .settings)
        #expect(router.queue == [.sheet(week)])
    }

    @Test("A shortcut's start is due over a sheet that never reached the screen")
    func shortcutOverStalledSheet() {
        let (router, now) = routerWithClock()
        router.open(whatsNew)
        now.withValue { $0 += HomeRouter.appearMaxWait + 1 }
        let start = HomeStart(activity: .running, isShortcut: true, askedAt: now.value)
        router.start(start)
        #expect(router.takeStart() == start)
        #expect(router.queue == [.sheet(whatsNew)])
    }

    // MARK: A shortcut under a sheet

    @Test("A shortcut's start that waits under a sheet is said, until it is taken or dropped")
    func shortcutWaitingIsSaid() {
        let (router, now) = routerWithClock()
        router.open(.settings)
        router.appeared()
        #expect(router.waitingShortcut == nil)
        router.start(shortcut)
        #expect(router.waitingShortcut == shortcut)

        // Still in time: nothing is dropped.
        now.withValue { $0 += HomeRouter.startMaxAge - 1 }
        router.dropExpiredStart()
        #expect(router.waitingShortcut == shortcut)

        now.withValue { $0 += 2 }
        router.dropExpiredStart()
        #expect(router.waitingShortcut == nil)
        router.close()
        router.dismissed()
        #expect(router.dueStart == nil)
    }

    @Test("A sport started from « Quel sport ? » closes its sheet and says nothing")
    func pickerStartIsNotSaid() {
        let (router, _) = routerWithClock()
        router.open(.sportPicker)
        router.appeared()
        router.close(thenStart: HomeStart(activity: .running, askedAt: Self.asked))
        #expect(router.waitingShortcut == nil)
    }
}
