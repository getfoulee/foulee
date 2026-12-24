import XCTest

/// The two journeys the smoke walk did not take (#737): a first launch through
/// the onboarding and its Santé permission, and the Bilan's picture shared.
/// The third, an outing started and ended, is `SmokeTests.testOuting`.
///
/// Capture mode, like the walk: the seeded day on every run, Santé's
/// permission answered by the capture double without a system prompt, and
/// nothing written anywhere but throwaway suites (`ScreenshotMode`).
@MainActor
final class JourneyTests: XCTestCase {
    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    /// Welcome, sports, goal, then Santé asked and the setup finished: the
    /// home opens on the seeded day.
    func testOnboarding() {
        let app = launchInCaptureMode(onboarding: true)
        tapWhenReady(app.buttons.labeled(ScreenshotCapture.label.start), "Commencer")
        tapWhenReady(app.buttons.labeled(ScreenshotCapture.label.next), "Continuer, sports")
        tapWhenReady(app.buttons.labeled(ScreenshotCapture.label.next), "Continuer, goal")

        // One button asks Santé and the motion, then leaves. Found by its
        // identifier: it reads « Terminer » when nothing is left to ask.
        tapWhenReady(app.buttons[ScreenshotCapture.onboardingFinish], "Onboarding finish button")
        waitForScreen(app.buttons[ScreenshotCapture.Card.streak], "Home")
    }

    /// The Bilan, its share sheet with the week's picture drawn, then the
    /// system's share sheet on top of it.
    func testSummaryShared() {
        let app = launchInCaptureMode()
        openWeekRecap(app)
        // The share button only shows once the period has something in it.
        tapWhenReady(app.buttons.labeled(ScreenshotCapture.label.shareSummary), "Partager le Bilan")
        let preview = app.images
            .matching(NSPredicate(format: "label BEGINSWITH %@", ScreenshotCapture.label.sharedPicture))
            .firstMatch
        waitForScreen(preview, "Shared picture")
        tapWhenReady(app.buttons.labeled(ScreenshotCapture.label.share), "Partager")
        waitForScreen(app.otherElements["ActivityListView"], "System share sheet")
    }
}
