import AppIntentsTesting
import XCTest

/// The App Intents through the system's own paths (#1059): the system finds
/// each intent in the installed app by its identifier and runs it out of
/// process, as Siri, Raccourcis, the widget and the control do. An intent
/// renamed or dropped from the app fails here (« does not expose any AppIntent
/// named … »).
///
/// `StartOutingIntent` is left out: running it starts a real outing in the
/// app, and AppIntentsTesting checks nothing of an intent it does not run.
@available(iOS 27, *)
@MainActor
final class IntentsTests: XCTestCase {
    private let definitions = IntentDefinitions(bundleIdentifier: "com.eno33.foulee")

    /// The system learns the app's intents when the app first launches: on a
    /// fresh install they are « not present » until then.
    override func setUp() async throws {
        try await super.setUp()
        let app = launchInCaptureMode()
        app.terminate()
    }

    /// « J'ai bu un verre », the widget's and the control's button. Without
    /// Santé's permission it answers with a dialog rather than a glass; either
    /// way it runs to its end.
    func testLogWaterRuns() async throws {
        try await definitions.intents["LogWaterIntent"].makeIntent().run()
    }

    /// « Où j'en suis aujourd'hui ».
    func testTodayStatusRuns() async throws {
        try await definitions.intents["TodayStatusIntent"].makeIntent().run()
    }
}
