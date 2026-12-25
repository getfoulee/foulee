import XCTest

/// Shared plumbing for the App Store capture run (issue #235).
///
/// This target is a **UI test bundle**: it drives the shipped app from another
/// process, so it cannot import app code. The strings below are therefore
/// duplicated from `ScreenshotMode` / `TodayAccessibility`, and
/// `ScreenshotModeTests` (in `FouleeTests`, which *can* import them) pins the
/// spellings so a rename can't silently detach the two halves.
enum ScreenshotCapture {
    /// Must equal `ScreenshotMode.launchArgument`.
    static let launchArgument = "-FouleeScreenshotMode"
    /// Must equal `ScreenshotMode.onboardingArgument`.
    static let onboardingArgument = "-FouleeScreenshotOnboarding"
    /// Must equal `ScreenshotMode.darkArgument`.
    static let darkArgument = "-FouleeScreenshotDark"

    /// A wrist recording an outing when the app opens.
    enum Wrist {
        case watch, garmin

        /// Must equal `ScreenshotMode.watchOutingArgument` and
        /// `ScreenshotMode.garminOutingArgument`.
        var argument: String {
            switch self {
            case .watch: "-FouleeScreenshotWatchOuting"
            case .garmin: "-FouleeScreenshotGarminOuting"
            }
        }

        /// The hero's button for that outing (`TodayHeroCard`).
        var heroButton: String {
            switch self {
            case .watch: ScreenshotCapture.label.heroWatch
            case .garmin: ScreenshotCapture.label.heroGarmin
            }
        }
    }

    /// The language of the run: French unless `tools/capture_screenshots.sh
    /// --language en` asked for the English boards (issue #592).
    static let isEnglish = ProcessInfo.processInfo.environment["FOULEE_CAPTURE_LANGUAGE"] == "en"

    /// Pinned whatever the host runs (issue #408): a simulator left in English
    /// groups thousands as « 8,240 » on the French boards. CI runners are in
    /// English; a developer's Mac usually is not, which is why the difference
    /// went unseen until the captures moved to CI.
    static let localeArguments = (isEnglish
        ? ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        : ["-AppleLanguages", "(fr)", "-AppleLocale", "fr_FR"]) + pseudoArguments

    /// Set by `tools/capture_screenshots.sh --pseudo` (issue #594): Xcode's
    /// double-length pseudo-language, which writes every localized string twice
    /// — « Get started Get started » — to show what a longer translation would
    /// truncate. For the layout review only, never for the store boards.
    ///
    /// It doubles the format, not the result: « Session in progress on @
    /// Session in progress on your watch your watch ». No exact label survives that, so
    /// the run looks elements up with `labeled(_:)`.
    static let isPseudo = ProcessInfo.processInfo.environment["FOULEE_CAPTURE_PSEUDO"] == "1"

    static let pseudoArguments = isPseudo ? ["-NSDoubleLocalizedStrings", "YES"] : []

    /// Set by `tools/capture_screenshots.sh --text-size` with an accessibility
    /// size (issue #597): the home then runs well past the screen, and the card
    /// a step taps may sit below the fold, not yet built by its lazy stack.
    static let isAccessibilityTextSize = ProcessInfo.processInfo
        .environment["FOULEE_CAPTURE_TEXT_SIZE"]?.hasPrefix("accessibility") == true

    /// The words the run finds its way by, in the run's language: the app's
    /// own strings, as `Foulee/Resources/Localizable.xcstrings` translates them.
    static let label = isEnglish ? Labels.english : Labels.french

    struct Labels {
        let start, heroWatch, heroGarmin, currentStreak, seeInHealth, stopSession: String
        let statistics, drankGlass, hydration, glassByGlass: String
        let walkAndRun, portions, settings, inProgress, goAgain, close: String
        /// The round button of a session's detail pushed in the Bilan.
        let back: String
        let stop, outingFinished, finish: String
        /// The onboarding's steps and its Santé switch (#737).
        let next: String
        /// The Bilan's share sheet (#737); `sharedPicture` begins its
        /// preview's label.
        let shareSummary, share, sharedPicture: String
        /// The weather sheet's heading. The seeded day is at 14:35 and its
        /// time slot began at 12:00, so the forecast is the current one.
        let currentForecast: String

        static let french = Labels(
            start: "Commencer", heroWatch: "Séance en cours sur ta montre",
            heroGarmin: "Séance en cours sur ta Garmin", currentStreak: "Jours d'affilée",
            seeInHealth: "Ouvrir Santé", stopSession: "Arrêter",
            statistics: "STATISTIQUES", drankGlass: "J'ai bu un verre", hydration: "Hydratation",
            glassByGlass: "Verre par verre", walkAndRun: "Marche et course",
            portions: "PORTIONS", settings: "Réglages", inProgress: "Sortie en cours", goAgain: "Démarrer\u{00A0}· Marche",
            close: "Fermer", back: "Retour", stop: "Arrêter", outingFinished: "Sortie terminée", finish: "OK",
            next: "Continuer",
            shareSummary: "Partager le Bilan", share: "Partager", sharedPicture: "Aperçu de l'image partagée",
            currentForecast: "Prévision actuelle à ton emplacement"
        )

        static let english = Labels(
            start: "Get started", heroWatch: "Session in progress on your watch",
            heroGarmin: "Session in progress on your Garmin", currentStreak: "Days in a row",
            seeInHealth: "Open Health", stopSession: "Stop",
            statistics: "STATISTICS", drankGlass: "I had a glass", hydration: "Hydration",
            glassByGlass: "Glass by glass", walkAndRun: "Walk and run",
            portions: "SEGMENTS", settings: "Settings", inProgress: "Outing in progress", goAgain: "Start\u{00A0}· Walk",
            close: "Close", back: "Back", stop: "Stop", outingFinished: "Workout finished", finish: "OK",
            next: "Continue",
            shareSummary: "Share the recap", share: "Share", sharedPicture: "Preview of the shared image",
            currentForecast: "Current forecast at your location"
        )
    }

    /// Set by `tools/capture_screenshots.sh --dark`. xcodebuild hands the test
    /// runner every `TEST_RUNNER_`-prefixed variable without the prefix, which
    /// is the only channel from the script into this process.
    static var isDark: Bool {
        ProcessInfo.processInfo.environment["FOULEE_CAPTURE_DARK"] == "1"
    }

    /// Must equal the `TodayAccessibility` constants.
    enum Card {
        static let streak = "today.card.streak"
        static let weather = "today.card.weather"
        static let week = "today.card.week"
        static let start = "today.button.start"
        static func metric(_ name: String) -> String { "today.card.metric.\(name)" }
    }

    /// The Bilan's page, as `TodayAccessibility.recapScreen` spells it.
    static let recapScreen = "recap.screen"

    /// The onboarding's finishing button, as
    /// `OnboardingPermissions.finishIdentifier` spells it: its title depends
    /// on what is left to ask.
    static let onboardingFinish = "onboarding.finish"

    /// How long a screen gets to appear before the run is called broken. Wide,
    /// because a capture run is unattended and a cold simulator launch on a
    /// loaded machine is genuinely slow — not because anything here is racy.
    static let timeout: TimeInterval = 30
}

@MainActor
extension XCUIElementQuery {
    /// The element showing `label`: that exact label, or under the
    /// pseudo-language one that contains it (`ScreenshotCapture.isPseudo`).
    func labeled(_ label: String) -> XCUIElement {
        guard ScreenshotCapture.isPseudo else { return self[label] }
        return matching(NSPredicate(format: "label CONTAINS %@", label)).firstMatch
    }

    /// The last element with `label`: the one on the screen presented last,
    /// when the screen under it says the same (#1208: the home's « Dernière
    /// sortie » card under the Bilan's row).
    func lastLabeled(_ label: String) -> XCUIElement {
        let query = matching(NSPredicate(format: ScreenshotCapture.isPseudo ? "label CONTAINS %@" : "label == %@", label))
        return query.element(boundBy: max(query.count - 1, 0))
    }
}

@MainActor
extension XCTestCase {
    /// Launch the app in capture mode. `onboarding` seeds the preferences as a
    /// fresh install so `RootView` renders the onboarding flow instead of the
    /// home; `wrist` starts it with an outing running on that watch.
    @discardableResult
    func launchInCaptureMode(onboarding: Bool = false, wrist: ScreenshotCapture.Wrist? = nil) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = [ScreenshotCapture.launchArgument] + ScreenshotCapture.localeArguments
        if onboarding { app.launchArguments.append(ScreenshotCapture.onboardingArgument) }
        if let wrist { app.launchArguments.append(wrist.argument) }
        if ScreenshotCapture.isDark { app.launchArguments.append(ScreenshotCapture.darkArgument) }
        app.launch()
        return app
    }

    /// Save the whole screen — status bar included, at the device's native
    /// pixel size — as a PNG attachment on the test result.
    ///
    /// Attachments rather than a direct file write: the test bundle runs inside
    /// the simulator's sandbox and has no business writing into the developer's
    /// checkout. `tools/capture_screenshots.sh` pulls them out of the result
    /// bundle afterwards, which is also what makes a CI run able to publish
    /// them as an artefact.
    func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: screenshotOfTheAppScreen(), quality: .original)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// The screen the app is drawn on. `XCUIScreen.main` is the iPhone Duo's
    /// outer screen, folded or not, so on the unfolded simulator it grabs a
    /// black frame (issue #666). The largest screen is no answer either: folded,
    /// the inner one stays powered and black. The one shaped like the app's
    /// window is — the two screens are 1.455 and 1.422 long side to short side.
    private func screenshotOfTheAppScreen() -> XCUIScreenshot {
        let screens = XCUIScreen.screens
        guard screens.count > 1 else { return XCUIScreen.main.screenshot() }
        func elongation(_ size: CGSize) -> CGFloat {
            max(size.width, size.height) / max(min(size.width, size.height), 1)
        }
        let window = elongation(XCUIApplication().frame.size)
        let screenshots = screens.map { $0.screenshot() }
        return screenshots.min { abs(elongation($0.image.size) - window) < abs(elongation($1.image.size) - window) }
            ?? XCUIScreen.main.screenshot()
    }

    /// Wait for `element`, then tap it. Fails the run rather than tapping into
    /// the void — a capture of the wrong screen is worse than no capture.
    /// Holds `element` once it exists: « Arrêter » ends an outing only when
    /// held about a second (#1211).
    func holdWhenReady(_ element: XCUIElement, _ description: String) {
        XCTAssertTrue(
            element.waitForExistence(timeout: ScreenshotCapture.timeout),
            "\(description) never appeared"
        )
        element.press(forDuration: 1.5)
    }

    func tapWhenReady(_ element: XCUIElement, _ description: String) {
        if ScreenshotCapture.isAccessibilityTextSize { scrollIntoView(element) }
        XCTAssertTrue(
            element.waitForExistence(timeout: ScreenshotCapture.timeout),
            "\(description) never appeared"
        )
        element.tap()
    }

    /// Close the sheet or screen on top with its « Fermer » button.
    func close(_ app: XCUIApplication) {
        tapWhenReady(app.buttons.labeled(ScreenshotCapture.label.close).firstMatch, "Close button")
    }

    /// Swipe until `element` can be tapped: down the screen first, then back
    /// up, since the previous step may have left it scrolled. Review runs only
    /// — a store board must not depend on where a swipe's momentum stopped.
    private func scrollIntoView(_ element: XCUIElement) {
        let app = XCUIApplication()
        _ = element.waitForExistence(timeout: 1)
        for _ in 0..<6 {
            if element.exists, element.isHittable { return }
            app.swipeUp()
        }
        for _ in 0..<12 {
            if element.exists, element.isHittable { return }
            app.swipeDown()
        }
    }

    /// Open the Bilan on the week from « Ta semaine », at the foot of the home:
    /// the hero's « Voir le bilan » is gone (#1313). Leaves the home scrolled
    /// down under the sheet; `scrollHomeToTop` brings it back.
    func openWeekRecap(_ app: XCUIApplication) {
        waitForScreen(app.buttons[ScreenshotCapture.Card.streak], "Home")
        // Only as far as the card: since #1415 it sits right under the start,
        // and scrolled to the end of a short home (the iPhone Duo's outer
        // screen) it slid under the status bar, where the tap opened nothing.
        let week = app.buttons[ScreenshotCapture.Card.week]
        var swipes = 0
        while !isWhollyOnScreen(week, in: app), swipes < 6 {
            app.swipeUp(velocity: .slow)
            swipes += 1
        }
        settleAfterScrolling()
        tapWhenReady(week, "Ta semaine")
        // A tap that lands while the scroll still moves opens nothing, and
        // nothing used to notice (#1492): one more tap once it has settled.
        // The caller then waits for the read, under a message of its own.
        let recap = app.descendants(matching: .any).matching(identifier: ScreenshotCapture.recapScreen).firstMatch
        if !recap.waitForExistence(timeout: 5) {
            settleAfterScrolling()
            if week.exists, week.isHittable { week.tap() }
        }
        waitForScreen(recap, "Bilan sheet")
    }

    /// Whether `element` is drawn whole inside the window, clear of the
    /// status bar.
    private func isWhollyOnScreen(_ element: XCUIElement, in app: XCUIApplication) -> Bool {
        guard element.exists else { return false }
        let window = app.windows.firstMatch.frame
        return element.frame.minY >= window.minY + 60 && element.frame.maxY <= window.maxY - 20
    }

    /// Back to the top of the home, where the header and the hero are.
    func scrollHomeToTop(_ app: XCUIApplication) {
        for _ in 0..<4 { app.swipeDown(velocity: .fast) }
    }

    /// Let a scroll come to rest and its indicator fade out before the shutter
    /// fires. Without it the only non-reproducible pixel in the whole set is
    /// the grey scroll bar on the hydration capture, which is still fading when
    /// the swipes return — verified: two runs differ on that file alone.
    func settleAfterScrolling() {
        Thread.sleep(forTimeInterval: 2)
    }

    /// Wait for `element` to exist without touching it — used to know a screen
    /// has finished loading before the shutter fires.
    func waitForScreen(_ element: XCUIElement, _ description: String) {
        XCTAssertTrue(
            element.waitForExistence(timeout: ScreenshotCapture.timeout),
            "\(description) never appeared"
        )
    }
}
