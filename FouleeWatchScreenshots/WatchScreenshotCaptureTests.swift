import XCTest

/// Drives the watch app in capture mode and photographs the three screens of
/// the App Store watch set (issues #239, #276). Names match the composer's
/// `shots` table — `watch-01-today`, `watch-02-session`, `watch-04-hydration`
/// (the store order since issue #582). `watch-03-jambes` went with the
/// session's « Jambes » page (#1331).
///
/// One launch, one pass: the home, the same home scrolled to the hydration
/// card, then the live session. The session step is last because it is the
/// only one that leaves the home.
///
/// Determinism does not depend on that order. Every number on screen comes from
/// `ScreenshotSeed`, served by `WatchScreenshotMode`; nothing here reads Santé,
/// and the session's elapsed clock is a seeded constant rather than a running
/// timer, so the shutter can fire whenever it likes.
@MainActor
final class WatchScreenshotCaptureTests: XCTestCase {
    /// Enough turns of the crown to reach the bottom of the home's scroll view
    /// on any watch in the set. Overshooting is free — the end clamps, and a
    /// clamped position is identical on every run whatever the momentum did.
    private static let crownTurns = 4

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    func testCaptureWatchScreens() {
        let app = launchWatchInCaptureMode()
        waitForWatchScreen(app.buttons.labeled(WatchScreenshotCapture.label.start), "Watch home")

        captureToday(app)
        captureHydration(app)
        captureSession(app)
    }

    // MARK: - Steps

    private func captureToday(_ app: XCUIApplication) {
        captureWatch("watch-01-today")
    }

    /// The hydration card sits below the stats grid, so this one is the home
    /// scrolled down — the same framing the iPhone's `07_hydration` uses.
    ///
    /// It lands mid-tile at the top: the clamped bottom of this home puts the
    /// last sliver of the stats grid on screen, so the board opens on two
    /// orphan « km » and « kcal » labels. Stated rather than stumbled into —
    /// the only alternative is parking the scroll partway up, and a partial
    /// scroll is the one thing here that would not be reproducible. See the
    /// scrolling rule in docs/RELEASE.md § 9.1.
    private func captureHydration(_ app: XCUIApplication) {
        // The crown, not a swipe (issue #440): « Démarrer » is pinned over the
        // bottom of the screen, outside the scroll view, and a swipe that
        // starts on it moves nothing. The crown scrolls whatever is under it.
        for _ in 0..<Self.crownTurns { XCUIDevice.shared.rotateDigitalCrown(delta: 1) }
        let drank = app.buttons.labeled(WatchScreenshotCapture.label.drank)
        waitForWatchScreen(drank, "Hydration card")
        settleWatchScrolling()
        // Existence is not enough: the card is in the hierarchy before any
        // scroll, and a home that had stopped scrolling still passed this step
        // and photographed itself twice (issue #440).
        XCTAssertTrue(drank.isHittable, "The home did not scroll to the hydration card")
        captureWatch("watch-04-hydration")
    }

    /// Starting a session records nothing: capture mode returns before
    /// `WatchWorkoutStore` opens an `HKWorkoutSession`, and this run never
    /// stops the session anyway.
    ///
    /// « Démarrer » starts straight away rather than asking which activity,
    /// because the watch resolves the question from the payload the phone
    /// synced and a freshly installed simulator has none — the capture script
    /// uninstalls first for exactly that reason. If it ever did ask, this step
    /// fails loudly on the missing sentinel instead of photographing the wrong
    /// screen.
    ///
    /// The sentinel is the « Séance » page itself — it used to be « Arrêter »,
    /// which issue #274 moved to its own page, then the « bpm » tile, which
    /// sits below the fold at the accessibility text sizes and became part of
    /// one VoiceOver element per tile (issue #600). The page's container is on
    /// screen at every size.
    ///
    /// **Verified by inverting it**, because a sentinel nobody has watched fail
    /// is a sentinel nobody should trust: with the pager's initial page set to
    /// `.controls` — the page left of « Séance » since ADR 0008 — this step
    /// fails. It fails at `waitForExistence`, which is
    /// the useful finding — a paged `TabView` does *not* keep the page it is
    /// not showing in the query hierarchy, so existence alone is already a
    /// framing check here and not merely a spelling one.
    ///
    /// `isHittable` stays anyway. It costs one line, it does not depend on that
    /// hierarchy behaviour holding in a future watchOS, and the failure it
    /// guards against — photographing the wrong page and shipping it to the App
    /// Store — is only ever noticed on release day.
    private func captureSession(_ app: XCUIApplication) {
        tapWatchElement(app.buttons.labeled(WatchScreenshotCapture.label.start), "Démarrer")
        let sentinel = app.descendants(matching: .any).labeled(WatchScreenshotCapture.label.session).firstMatch
        waitForWatchScreen(sentinel, "Session in progress")
        XCTAssertTrue(sentinel.isHittable, "Session page is not the page on screen")
        captureWatch("watch-02-session")
    }
}
