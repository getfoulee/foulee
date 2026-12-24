import Dependencies
import FouleeDomain
import Foundation
import Testing
@testable import Foulee

/// The home presents one sheet or one full screen at a time, and what is
/// asked meanwhile waits for it to close (#1582).
@Suite("HomeRouter")
struct HomeRouterTests {
    private static let asked = referenceNoon

    /// A router whose clock reads `seconds` after a start was asked.
    private func router(after seconds: TimeInterval = 0) -> HomeRouter {
        withDependencies {
            $0.date = .constant(Self.asked.addingTimeInterval(seconds))
        } operation: {
            HomeRouter()
        }
    }

    private let week = HomeSheet.recap(RecapRequest(kind: .week))
    private let shortcut = HomeStart(activity: .running, isShortcut: true, askedAt: asked)

    /// Opens `sheet` and puts it on screen, as the home reports it.
    private func show(_ sheet: HomeSheet, in router: HomeRouter) {
        router.open(sheet)
        router.appeared()
    }

    // MARK: One at a time

    @Test("A sheet asked on a bare home opens at once")
    func opensAtOnce() {
        let router = router()
        #expect(router.isHomeFrontmost)
        router.open(.settings)
        #expect(router.sheet == .settings)
        #expect(router.cover == nil)
        #expect(!router.isHomeFrontmost)
    }

    @Test("A second presentation waits for the first to close, sheet or full screen")
    func oneAtATime() {
        let router = router()
        show(.settings, in: router)
        router.open(week)
        router.open(.mirror)
        #expect(router.sheet == .settings)
        #expect(router.cover == nil)
        #expect(router.queue == [.sheet(week), .cover(.mirror)])

        router.close()
        // Leaving, not gone: nothing rises yet, and the home counts as bare.
        #expect(router.presented == nil)
        #expect(router.isHomeFrontmost)
        #expect(router.queue.count == 2)

        #expect(router.dismissed() == .sheet(.settings))
        #expect(router.sheet == week)
        #expect(router.cover == nil)

        router.appeared()
        router.close()
        #expect(router.dismissed() == .sheet(week))
        #expect(router.presented == .cover(.mirror))
        #expect(router.queue.isEmpty)
    }

    @Test("A presentation asked while another is leaving waits for it to be gone")
    func waitsForTheOneLeaving() {
        let router = router()
        show(.settings, in: router)
        router.close()
        router.open(week)
        #expect(router.presented == nil)
        router.dismissed()
        #expect(router.sheet == week)
    }

    @Test("The same presentation asked twice opens once")
    func askedTwiceOpensOnce() {
        let router = router()
        show(.settings, in: router)
        router.open(.settings)
        router.open(week)
        router.open(week)
        #expect(router.queue == [.sheet(week)])
    }

    @Test("A sheet swiped away clears through its binding and frees the next")
    func swipedAway() {
        let router = router()
        show(.weather, in: router)
        router.open(.settings)
        router.shownSheet = nil
        #expect(router.sheet == nil)
        #expect(router.dismissed() == .sheet(.weather))
        #expect(router.sheet == .settings)
    }

    @Test("A presentation taken down before it reached the screen does not block the line")
    func closedBeforeAppearing() {
        let router = router()
        router.open(.mirror)
        router.open(.settings)
        // Never appeared: no dismissal will be reported.
        router.close()
        #expect(router.sheet == .settings)
        // A dismissal nobody was waiting for changes nothing.
        #expect(router.dismissed() == nil)
        #expect(router.sheet == .settings)
    }

    // MARK: The relays

    @Test("« Voir le bilan » of the statistics opens the Bilan once their sheet is gone, before the others")
    func recapAfterStats() {
        let router = router()
        show(.stats(.minutes), in: router)
        router.open(.settings)
        let month = HomePresentation.sheet(.recap(RecapRequest(kind: .month)))
        router.close(thenOpen: month)
        #expect(router.presented == nil)
        #expect(router.dismissed() == .sheet(.stats(.minutes)))
        #expect(router.presented == month)
        #expect(router.queue == [.sheet(.settings)])
    }

    @Test("« Voir le détail » opens the session's detail once the session screen is gone")
    func detailAfterSession() {
        let router = router()
        router.sessionChanged(onScreen: true)
        router.appeared()
        #expect(router.cover == .session)
        let detail = HomeSheet.outing(.finished(DateInterval(start: Self.asked, duration: 600)))
        router.open(detail)
        #expect(router.sheet == nil)

        router.sessionChanged(onScreen: false)
        #expect(router.cover == nil)
        #expect(router.dismissed() == .cover(.session))
        #expect(router.sheet == detail)
    }

    @Test("A sport started from « Quel sport ? » starts once the sheet is gone")
    func pickedStart() {
        let router = router(after: 1)
        show(.sportPicker, in: router)
        let start = HomeStart(activity: .hiking, onWatch: true, askedAt: Self.asked)
        router.close(thenStart: start)
        // A cover cannot rise from a closing sheet.
        #expect(router.dueStart == nil)
        #expect(router.takeStart() == nil)
        router.dismissed()
        #expect(router.dueStart == start)
        #expect(router.takeStart() == start)
        // Taken once.
        #expect(router.takeStart() == nil)
    }

    @Test("A start that waits goes before the sheets in line, which open after it")
    func startGoesFirst() {
        let router = router(after: 1)
        show(.sportPicker, in: router)
        router.open(week)
        router.close(thenStart: HomeStart(activity: .walking, askedAt: Self.asked))
        router.dismissed()
        #expect(router.presented == nil)
        #expect(router.takeStart() != nil)
        // The start put nothing up (asked of the watch): the line moves on.
        router.advance()
        #expect(router.sheet == week)
    }

    // MARK: Shortcuts and links

    @Test("A shortcut's start on a bare home is due at once")
    func shortcutOnBareHome() {
        let router = router(after: 1)
        router.start(shortcut)
        #expect(router.takeStart() == shortcut)
    }

    @Test("A shortcut's start under a sheet waits for the sheet to close")
    func shortcutUnderSheet() {
        let router = router(after: 5)
        show(.settings, in: router)
        router.start(shortcut)
        #expect(router.takeStart() == nil)
        #expect(router.sheet == .settings)
        router.close()
        router.dismissed()
        #expect(router.takeStart() == shortcut)
    }

    @Test("A start that waited too long is dropped, and the line moves on")
    func staleStartIsDropped() {
        let router = router(after: HomeRouter.startMaxAge + 1)
        show(.settings, in: router)
        router.open(week)
        router.start(shortcut)
        router.close()
        router.dismissed()
        #expect(router.takeStart() == nil)
        #expect(router.dueStart == nil)
        #expect(router.sheet == week)
    }

    /// A shortcut run during the onboarding reaches the home only when the
    /// installation ends, with the instant it was asked at (#1586).
    @Test("A shortcut asked before the home existed starts nothing once the home is there")
    func shortcutAskedDuringOnboarding() {
        let router = router(after: 120)
        router.start(shortcut)
        #expect(router.takeStart() == nil)
        #expect(router.dueStart == nil)
    }

    @Test("A shortcut's start is ignored while a session is on screen or about to be")
    func sessionOnScreenWins() {
        let router = router()
        router.sessionChanged(onScreen: true)
        router.start(shortcut)
        router.appeared()
        router.sessionChanged(onScreen: false)
        router.dismissed()
        #expect(router.takeStart() == nil)

        show(.settings, in: router)
        router.sessionChanged(onScreen: true)
        router.start(shortcut)
        router.close()
        router.dismissed()
        #expect(router.cover == .session)
        #expect(router.takeStart() == nil)
    }

    @Test("A link to the Bilan arriving under a sheet opens when the sheet closes")
    func linkUnderSheet() {
        let router = router()
        show(.hydration, in: router)
        router.open(week)
        #expect(router.sheet == .hydration)
        router.close()
        router.dismissed()
        #expect(router.sheet == week)
    }

}

/// The iPhone's outing and the wrist's share the home's one full screen.
@Suite("HomeRouter, the two sessions")
struct HomeRouterSessionTests {
    private static let asked = referenceNoon
    private let week = HomeSheet.recap(RecapRequest(kind: .week))

    private func router() -> HomeRouter {
        withDependencies { $0.date = .constant(Self.asked) } operation: { HomeRouter() }
    }

    private func show(_ sheet: HomeSheet, in router: HomeRouter) {
        router.open(sheet)
        router.appeared()
    }

    @Test("The iPhone's outing asked under a sheet takes its screen when the sheet closes")
    func sessionUnderSheet() {
        let router = router()
        show(.settings, in: router)
        router.sessionChanged(onScreen: true)
        #expect(router.cover == nil)
        router.close()
        router.dismissed()
        #expect(router.cover == .session)
    }

    @Test("An outing that ended before its screen rose leaves the line")
    func sessionEndedInLine() {
        let router = router()
        show(.settings, in: router)
        router.sessionChanged(onScreen: true)
        router.sessionChanged(onScreen: false)
        #expect(router.queue.isEmpty)
    }

    @Test("A mirror that answers a start asked from the iPhone opens its screen")
    func mirrorAskedFromHere() {
        let router = router()
        let handsOver = router.wristChanged(isMirroring: true, askedFromHere: { true }, isWalking: false)
        #expect(!handsOver)
        #expect(router.cover == .mirror)
    }

    @Test("A mirror nobody asked for opens nothing and hands nothing over")
    func mirrorFromTheWrist() {
        let router = router()
        let handsOver = router.wristChanged(isMirroring: true, askedFromHere: { false }, isWalking: false)
        #expect(!handsOver)
        #expect(router.presented == nil)
    }

    @Test("A mirror during the iPhone's outing hands it over, then takes its screen, without the detail asked")
    func mirrorDuringOuting() {
        let router = router()
        router.sessionChanged(onScreen: true)
        router.appeared()
        #expect(router.wristChanged(isMirroring: true, askedFromHere: { false }, isWalking: true))
        // The same state told again asks for nothing more.
        #expect(!router.wristChanged(isMirroring: true, askedFromHere: { false }, isWalking: true))
        #expect(router.cover == .session)

        router.open(.outing(.finished(DateInterval(start: Self.asked, duration: 600))))
        router.open(week)
        router.sessionChanged(onScreen: false)
        router.dismissed()
        #expect(router.cover == .mirror)
        #expect(router.queue == [.sheet(week)])
    }

    @Test("The wrist's end closes its screen, or takes it out of the line")
    func wristEnds() {
        let router = router()
        _ = router.wristChanged(isMirroring: true, askedFromHere: { true }, isWalking: false)
        router.appeared()
        _ = router.wristChanged(isMirroring: false, askedFromHere: { false }, isWalking: false)
        #expect(router.cover == nil)
        router.dismissed()

        show(.settings, in: router)
        _ = router.wristChanged(isMirroring: true, askedFromHere: { true }, isWalking: false)
        #expect(router.queue == [.cover(.mirror)])
        _ = router.wristChanged(isMirroring: false, askedFromHere: { false }, isWalking: false)
        #expect(router.queue.isEmpty)
    }

    @Test("An outing that ends after the wrist stopped leaves the home bare")
    func wristStoppedBeforeTheOutingClosed() {
        let router = router()
        router.sessionChanged(onScreen: true)
        router.appeared()
        _ = router.wristChanged(isMirroring: true, askedFromHere: { false }, isWalking: true)
        _ = router.wristChanged(isMirroring: false, askedFromHere: { false }, isWalking: true)
        router.sessionChanged(onScreen: false)
        router.dismissed()
        #expect(router.presented == nil)
    }

    @Test("A wrist gone silent keeps its screen; the end, when it comes, closes it")
    func silentWristKeepsItsScreen() {
        let router = router()
        _ = router.wristChanged(isMirroring: true, askedFromHere: { true }, isWalking: false)
        router.appeared()
        _ = router.wristChanged(isMirroring: false, isSilent: true, askedFromHere: { false }, isWalking: false)
        #expect(router.cover == .mirror)

        _ = router.wristChanged(isMirroring: false, askedFromHere: { false }, isWalking: false)
        #expect(router.cover == nil)
    }

    @Test("A wrist gone silent leaves the line, and no longer takes the place of the iPhone's outing")
    func silentWristLeavesTheLine() {
        let router = router()
        show(.settings, in: router)
        _ = router.wristChanged(isMirroring: true, askedFromHere: { true }, isWalking: false)
        #expect(router.queue == [.cover(.mirror)])
        _ = router.wristChanged(isMirroring: false, isSilent: true, askedFromHere: { false }, isWalking: false)
        #expect(router.queue.isEmpty)
    }

    @Test("A wrist heard again hands over the outing the iPhone started meanwhile")
    func wristHeardAgainHandsOver() {
        let router = router()
        _ = router.wristChanged(isMirroring: true, askedFromHere: { false }, isWalking: false)
        _ = router.wristChanged(isMirroring: false, isSilent: true, askedFromHere: { false }, isWalking: false)
        router.sessionChanged(onScreen: true)
        router.appeared()
        #expect(router.wristChanged(isMirroring: true, askedFromHere: { false }, isWalking: true))
    }
}
